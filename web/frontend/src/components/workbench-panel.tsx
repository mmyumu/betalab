"use client";

import { useRef, useState } from "react";
import type { DragEvent, MouseEvent, PointerEvent, ReactNode } from "react";

import { MovableStation } from "./movable-station";
import { useBenchGestures } from "./laboratory";
import { BenchToolCard } from "@/components/bench-tool-card";
import { ProduceLotCard } from "@/components/produce-lot-card";
import { ProduceLotStatusBadge } from "@/components/produce-lot-status-badge";
import { dragAffordanceClassName } from "@/lib/drag-affordance";
import { executeWorkbenchLabelDropCommand } from "@/lib/label-drop-command-executor";
import { resolveLabelDropCommand } from "@/lib/label-drop-command-resolver";
import { readLabelDragPayload } from "@/lib/label-drop-resolver";
import { canResolveWorkbenchSlotDrop } from "@/lib/workbench-slot-drop-resolver";
import {
  hasCompatibleDropTarget,
  readBenchToolDragPayload,
  readDragDescriptor,
  readEquipmentToolDragPayload,
  readProduceDragPayload,
  readToolbarDragPayload,
} from "@/lib/workbench-dnd";
import type { EquipmentToolDragPayload } from "@/lib/workbench-dnd";
import type {
  BenchLabel,
  BenchSlot,
  BenchToolInstance,
  ExperimentProduceLot,
  LimsLabelTicketDragPayload,
  ProduceDragPayload,
  ToolbarDragPayload,
} from "@/types/workbench";
import type { MoveObjectPayload } from "@/types/api-payloads";
import { useI18n, type TranslatePlural } from "@/lib/i18n";

type ToolDropPayload = EquipmentToolDragPayload;

export type WorkbenchPanelHandlers = {
  canDragBenchTool?: (slotId: string, tool: BenchToolInstance) => boolean;
  isBenchSlotHighlighted?: (slot: BenchSlot) => boolean;
  onAddWorkbenchSlot?: () => void;
  onApplyLimsLabelTicket?: (targetSlotId: string, payload: LimsLabelTicketDragPayload) => void;
  onApplySampleLabel?: (slotId: string) => void;
  onBenchToolClick?: (slotId: string, tool: BenchToolInstance, event: MouseEvent<HTMLElement>) => void;
  onBenchToolDragEnd?: () => void;
  onBenchToolDragStart?: (slotId: string, tool: BenchToolInstance, dataTransfer: DataTransfer) => void;
  onBenchToolDrop?: (targetSlotId: string, payload: ToolDropPayload) => void;
  onBenchToolIllustrationClick?: (slotId: string, tool: BenchToolInstance, event: MouseEvent<HTMLButtonElement>) => void;
  onBenchToolPointerDown?: (slotId: string, tool: BenchToolInstance, event: PointerEvent<HTMLElement>) => void;
  onBenchToolPointerUp?: (slotId: string, tool: BenchToolInstance, event: PointerEvent<HTMLElement>) => void;
  onMoveObject?: (payload: MoveObjectPayload) => void;
  onProduceDrop?: (targetSlotId: string, payload: ProduceDragPayload) => void;
  onProduceLotClick?: (slotId: string, produceLot: ExperimentProduceLot) => void;
  onProduceLotDragStart?: (slotId: string, produceLot: ExperimentProduceLot, dataTransfer: DataTransfer) => void;
  onRemoveLiquid?: (slotId: string, liquidId: string) => void;
  onRemoveWorkbenchSlot?: (slotId: string) => void;
  onSampleLabelDragEnd?: () => void;
  onSampleLabelDragStart?: (slotId: string, label: BenchLabel, dataTransfer: DataTransfer) => void;
  onSampleLabelTextChange?: (slotId: string, labelId: string, sampleLabelText: string) => void;
  onStoreWorkbenchTool?: (slotId: string) => void;
  onToggleToolSeal?: (slotId: string, tool: BenchToolInstance) => void;
  onToolbarItemDrop?: (slotId: string, payload: ToolbarDragPayload) => void;
};

type WorkbenchPanelProps = {
  experimentId?: string;
  dndDisabled?: boolean;
  handlers?: WorkbenchPanelHandlers;
  renderPendingContent?: (slot: BenchSlot, tool: BenchToolInstance | null) => ReactNode;
  slots: BenchSlot[];
};

function formatProduceLotMetadata(tn: TranslatePlural, produceLot: ExperimentProduceLot) {
  return produceLot.unitCount === null ? "" : tn("produce.unitCount", produceLot.unitCount);
}

export function WorkbenchPanel({
  experimentId,
  dndDisabled = false,
  handlers = {},
  renderPendingContent,
  slots,
}: WorkbenchPanelProps) {
  const { t, tn, locale } = useI18n();
  const bench = useBenchGestures();
  const [dragged, setDragged] = useState<string>();
  const [selected, setSelected] = useState<string>();
  const [isCollapsed, setIsCollapsed] = useState(false);
  const headerPressStartRef = useRef<{ x: number; y: number } | null>(null);
  const {
    canDragBenchTool,
    isBenchSlotHighlighted,
    onAddWorkbenchSlot,
    onApplyLimsLabelTicket,
    onApplySampleLabel,
    onBenchToolClick,
    onBenchToolDragEnd,
    onBenchToolDragStart,
    onBenchToolDrop,
    onBenchToolIllustrationClick,
    onBenchToolPointerDown,
    onBenchToolPointerUp,
    onMoveObject,
    onProduceDrop,
    onProduceLotClick,
    onProduceLotDragStart,
    onRemoveLiquid,
    onRemoveWorkbenchSlot,
    onSampleLabelDragEnd,
    onSampleLabelDragStart,
    onSampleLabelTextChange,
    onStoreWorkbenchTool,
    onToggleToolSeal,
    onToolbarItemDrop,
  } = handlers;

  const toggleCollapsed = () => {
    setIsCollapsed((current) => !current);
  };

  const handleHeaderClick = (event: MouseEvent<HTMLDivElement>) => {
    const target = event.target as HTMLElement | null;
    if (target?.closest("button, input, textarea, select, a, [role='button']")) {
      return;
    }

    const start = headerPressStartRef.current;
    headerPressStartRef.current = null;
    if (start && Math.hypot(event.clientX - start.x, event.clientY - start.y) > 6) {
      return;
    }

    toggleCollapsed();
  };

  const canAcceptWorkbenchDrop = (event: DragEvent<HTMLElement>, slot: BenchSlot) => {
    if (dndDisabled) {
      return false;
    }

    const descriptor = readDragDescriptor(event.dataTransfer);
    if (!descriptor) {
      return false;
    }

    if (
      descriptor.entityKind === "tool" ||
      descriptor.entityKind === "liquid" ||
      descriptor.entityKind === "produce" ||
      descriptor.entityKind === "sample_label" ||
      descriptor.entityKind === "lims_label_ticket"
    ) {
      return canResolveWorkbenchSlotDrop(event.dataTransfer, slot);
    }

    if (
      !(slot.dropTargetTypes ?? []).some((targetType) =>
        hasCompatibleDropTarget(event.dataTransfer, targetType),
      )
    ) {
      return false;
    }

    return false;
  };

  const handleDrop = (event: DragEvent<HTMLElement>, slot: BenchSlot) => {
    if (dndDisabled) {
      return;
    }
    if (!canAcceptWorkbenchDrop(event, slot)) {
      return;
    }

    event.preventDefault();

    const equipmentToolPayload = readEquipmentToolDragPayload(event.dataTransfer);
    if (equipmentToolPayload) {
      onBenchToolDrop?.(slot.id, equipmentToolPayload);
      return;
    }

    const producePayload = readProduceDragPayload(event.dataTransfer);
    if (producePayload) {
      onProduceDrop?.(slot.id, producePayload);
      return;
    }

    const labelDragPayload = readLabelDragPayload(event.dataTransfer);
    if (labelDragPayload) {
      const command = resolveLabelDropCommand(labelDragPayload, {
        kind: "workbench_slot",
        slotId: slot.id,
      });
      if (!command) {
        return;
      }
      executeWorkbenchLabelDropCommand(command, {
        applyPrintedLimsLabel: (payload) => {
          onApplyLimsLabelTicket?.(payload.slot_id, labelDragPayload.payload as LimsLabelTicketDragPayload);
        },
        applySampleLabelToWorkbenchTool: (payload) => {
          onApplySampleLabel?.(payload.slot_id);
        },
        moveObject: (payload) => {
          onMoveObject?.(payload);
        },
      });
      return;
    }

    const payload = readToolbarDragPayload(event.dataTransfer);
    if (!payload) {
      return;
    }

    onToolbarItemDrop?.(slot.id, payload);
  };

  return (
    <section className="bench-island" onKeyDown={event => {
      if (event.key === "Escape") setSelected(undefined);
    }}>
      <div
        aria-expanded={!isCollapsed}
        className={`${dragAffordanceClassName} bg-white/70 px-4 py-1.5 backdrop-blur xl:px-5 xl:py-2 ${
          isCollapsed ? "" : "border-b border-teal-200/80"
        }`}
        data-widget-drag-handle="true"
        data-testid="workbench-header"
        onClick={handleHeaderClick}
        onMouseDown={(event) => {
          headerPressStartRef.current = { x: event.clientX, y: event.clientY };
        }}
        onPointerDown={(event) => {
          headerPressStartRef.current = { x: event.clientX, y: event.clientY };
        }}
      >
        <div className="flex items-center justify-between gap-3">
          <div className="flex items-center gap-2.5">
            <p className="text-[13px] font-semibold uppercase tracking-[0.16em] text-teal-800">
              {t("workbench.title")}
            </p>
            <span
              aria-hidden="true"
              className={`text-sm text-teal-800 transition-transform ${
                isCollapsed ? "" : "rotate-180"
              }`}
            >
              ▾
            </span>
          </div>

          <div className="flex items-center gap-2">
            <button
              aria-label={t("workbench.addStation")}
              className="inline-flex h-9 w-9 shrink-0 items-center justify-center rounded-full border border-teal-200 bg-white/85 text-base font-semibold text-teal-800 transition hover:border-teal-300 hover:bg-white"
              data-testid="add-workbench-slot-button"
              disabled={dndDisabled || bench?.locked}
              onClick={() => {
                onAddWorkbenchSlot?.();
              }}
              type="button"
            >
              +
            </button>
          </div>
        </div>
      </div>

      {isCollapsed ? null : (
        <div className="station-row">
          <div className="station-grid">
          {slots.map((slot) => {
            const tool = slot.tool;
            const vessel = bench?.items.find(v => v.id === tool?.id);
            const canPair = (source?: string) => !!source && !!vessel && source !== vessel.id &&
              !bench?.locked && !dndDisabled && bench?.items.some(v => v.id === source);
            const pendingContent = renderPendingContent?.(slot, tool) ?? null;
            const surfaceProduceLots = slot.surfaceProduceLots ?? [];
            const highlightsWorkbenchDrop = isBenchSlotHighlighted?.(slot) ?? false;
            const canAcceptWorkbenchDragOver = (event: DragEvent<HTMLElement>) => {
              if (isBenchSlotHighlighted) {
                return highlightsWorkbenchDrop;
              }

              return canAcceptWorkbenchDrop(event, slot);
            };

            return (
              <MovableStation
                key={JSON.stringify([experimentId, slot.id])}
                id={slot.id}
                label={slot.label}
                experimentId={experimentId}
                disabled={dndDisabled}
                title={
                  <button
                    aria-label={t("workbench.removeStation", { slot: slot.label })}
                    className="inline-flex h-8 w-8 items-center justify-center rounded-full border border-slate-200 bg-white text-slate-400 transition hover:border-slate-300 hover:text-slate-600 disabled:cursor-not-allowed disabled:opacity-40"
                    data-testid={`remove-workbench-slot-button-${slot.id}`}
                    disabled={tool !== null || surfaceProduceLots.length > 0}
                    onClick={() => {
                      if (tool !== null || surfaceProduceLots.length > 0) {
                        return;
                      }
                      onRemoveWorkbenchSlot?.(slot.id);
                    }}
                    type="button"
                  >
                    <svg
                      aria-hidden="true"
                      className="h-3.5 w-3.5"
                      fill="none"
                      viewBox="0 0 16 16"
                      xmlns="http://www.w3.org/2000/svg"
                    >
                      <path
                        d="M4 8H12"
                        stroke="currentColor"
                        strokeLinecap="round"
                        strokeWidth="1.6"
                      />
                    </svg>
                  </button>
                }
              >
                <div
                  className={`station-target transition-colors ${
                    highlightsWorkbenchDrop
                      ? "border-sky-300 bg-sky-50/70 ring-2 ring-sky-200/80"
                      : "border-slate-300"
                  }`}
                  data-drop-highlighted={highlightsWorkbenchDrop ? "true" : "false"}
                  data-testid={`bench-slot-${slot.id}`}
                  data-pour-target={!!canPair(dragged ?? selected)}
                  data-picked={!!vessel && vessel.id === selected}
                  onDragOverCapture={event => {
                    if (!canPair(dragged)) return;
                    event.preventDefault();
                    event.stopPropagation();
                  }}
                  onDropCapture={event => {
                    if (!vessel || !canPair(dragged)) return;
                    const payload = readBenchToolDragPayload(event.dataTransfer);
                    if (!payload || payload.entityId !== dragged) return;
                    event.preventDefault();
                    event.stopPropagation();
                    setDragged(undefined);
                    onBenchToolDragEnd?.();
                    bench?.open(payload.entityId, vessel.id);
                  }}
                  onDragOver={(event) => {
                    if (!canAcceptWorkbenchDragOver(event)) {
                      return;
                    }
                    event.preventDefault();
                  }}
                  onDrop={(event) => handleDrop(event, slot)}
                >
                  {tool ? (
                    <BenchToolCard
                      draggable={
                        !dndDisabled && (canDragBenchTool ? canDragBenchTool(slot.id, tool) : false)
                      }
                      onClick={(event) => {
                        onBenchToolClick?.(slot.id, tool, event);
                      }}
                      onDragStart={(event) => {
                        if (!onBenchToolDragStart) {
                          return;
                        }
                        onBenchToolDragStart(slot.id, tool, event.dataTransfer);
                        setSelected(undefined);
                        if (vessel) {
                          setDragged(vessel.id);
                          const glass = event.currentTarget.querySelector("canvas");
                          if (glass) event.dataTransfer.setDragImage?.(glass, 68, 96);
                        }
                      }}
                      onProduceLotDragEnd={() => {
                        onBenchToolDragEnd?.();
                      }}
                      onProduceLotDragStart={
                        dndDisabled
                          ? undefined
                          : (produceLot, event) => {
                              onProduceLotDragStart?.(slot.id, produceLot, event.dataTransfer);
                            }
                      }
                      onProduceLotClick={
                        tool.toolType === "cutting_board"
                          ? (produceLot) => {
                              onProduceLotClick?.(slot.id, produceLot);
                            }
                          : undefined
                      }
                      onDragEnd={() => {
                        setDragged(undefined);
                        onBenchToolDragEnd?.();
                      }}
                      onPointerDown={(event) => {
                        onBenchToolPointerDown?.(slot.id, tool, event);
                      }}
                      onPointerUp={(event) => {
                        onBenchToolPointerUp?.(slot.id, tool, event);
                      }}
                      onToolIllustrationClick={(event) => {
                        if (vessel && !dndDisabled && !bench?.locked) {
                          if (canPair(selected)) bench?.open(selected!, vessel.id);
                          setSelected(selected ? undefined : vessel.id);
                        } else onBenchToolIllustrationClick?.(slot.id, tool, event);
                      }}
                      onRemoveLiquid={(liquidId) => {
                        onRemoveLiquid?.(slot.id, liquidId);
                      }}
                      onSampleLabelTextChange={(labelId, sampleLabelText) => {
                        onSampleLabelTextChange?.(slot.id, labelId, sampleLabelText);
                      }}
                      onStore={
                        tool.isStorable
                          ? () => {
                              onStoreWorkbenchTool?.(slot.id);
                            }
                          : undefined
                      }
                      onToggleSeal={() => {
                        onToggleToolSeal?.(slot.id, tool);
                      }}
                      onSampleLabelDragEnd={onSampleLabelDragEnd}
                      onSampleLabelDragStart={
                        dndDisabled
                          ? undefined
                          : (label, event) => {
                              onSampleLabelDragStart?.(slot.id, label, event.dataTransfer);
                            }
                      }
                      pendingContent={pendingContent}
                      tool={tool}
                    />
                  ) : pendingContent ? (
                    <div className="flex min-h-56 flex-col justify-center p-1">{pendingContent}</div>
                  ) : surfaceProduceLots.length > 0 ? (
                    <div className="flex min-h-56 flex-col justify-between p-1">
                      <div>
                        <p className="text-base font-semibold text-slate-950">{t("workbench.stationSurface")}</p>
                        <p className="mt-1 text-xs text-slate-600">
                          {t("workbench.produceContaminates")}
                        </p>
                      </div>
                      <div className="mt-3 space-y-2">
                        {surfaceProduceLots.map((produceLot) => (
                          <ProduceLotCard
                            className="shadow-sm"
                            dataTestId={`bench-surface-produce-lot-${produceLot.id}`}
                            draggable={!dndDisabled && Boolean(onProduceLotDragStart)}
                            footerBadge={<ProduceLotStatusBadge produceLot={produceLot} />}
                            key={produceLot.id}
                            metadata={formatProduceLotMetadata(tn, produceLot)}
                            onClick={() => {
                              onProduceLotClick?.(slot.id, produceLot);
                            }}
                            onDragEnd={() => {
                              onBenchToolDragEnd?.();
                            }}
                            onDragStart={(event) => {
                              if (dndDisabled) {
                                return;
                              }
                              onProduceLotDragStart?.(slot.id, produceLot, event.dataTransfer);
                            }}
                            produceLot={produceLot}
                            variant="compact"
                          />
                        ))}
                      </div>
                    </div>
                  ) : (
                    <div className="empty-stand">
                      {bench ? (
                        <button type="button" className="stock-spot" data-testid={"stock-" + slot.id}
                          disabled={dndDisabled || bench.locked}
                          aria-label={(locale === "fr" ? "Inventaire" : "Inventory") + " · " + slot.label}
                          onClick={() => bench.stock(slot.id)}>
                          <span aria-hidden>+</span>
                          <small>{locale === "fr" ? "Inventaire" : "Inventory"}</small>
                        </button>
                      ) : <p className="empty-name">{t("workbench.emptyStation")}</p>}
                    </div>
                  )}
                </div>
              </MovableStation>
            );
          })}
          </div>
        </div>
      )}
    </section>
  );
}
