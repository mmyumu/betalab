"use client";

import { StationContext } from "./station-context";
import { useContext, useEffect, useRef, useState } from "react";
import { TubeCapContext } from "./illustrations/instrument-tube";
import { createPortal } from "react-dom";
import type { GrinderDndApi } from "@/hooks/use-grinder-dnd";
import { DropDraftCard } from "./drop-draft-card";
import { canResolveActiveDragOnTool } from "@/lib/tool-drop-resolver";
import { resolveProduceMoveObjectPayload } from "@/lib/produce-dnd-object-command";
import { vesselContents } from "@/lib/vessel-contents";
import { useI18n } from "@/lib/i18n";
import { resolveToolDropCommand } from "@/lib/tool-drop-command-resolver";
import type { MoveObjectPayload } from "@/types/api-payloads";
import type { BenchSlot, BenchToolInstance, ExperimentWorkspaceWidget, ProduceDragPayload } from "@/types/workbench";
import { CentrifugeIllustration } from "./illustrations/centrifuge-illustration";
import { CryogenicGrinderIllustration } from "./illustrations/cryogenic-grinder-illustration";
import { IceBathIllustration } from "./illustrations/ice-bath-illustration";
import { VortexMixerIllustration } from "./illustrations/vortex-mixer-illustration";
import "./instrument-view.css";

type Device = "vortex" | "centrifuge" | "ice_bath" | "grinder";
type Props = {
  device: Device;
  widget: ExperimentWorkspaceWidget;
  slots: BenchSlot[];
  grinder: GrinderDndApi;
  draft: {
    handleConfirmDropDraft: () => void;
    handleUpdateDropDraftField: (id: string, value: number) => void;
    setPendingDropDraft: (draft: null) => void;
  };
  busy: boolean;
  onStart?: () => void;
  onSeal?: () => void;
  onMove: (payload: MoveObjectPayload) => void;
};

const names = {
  vortex: "widget.vortex_mixer", centrifuge: "widget.centrifuge",
  ice_bath: "widget.ice_bath", grinder: "widget.cryogenic_grinder",
} as const;

export function InstrumentView(props: Props) {
  const { t, locale } = useI18n();
  const [open, setOpen] = useState(false);
  const primary=useContext(StationContext)?.[0];
  useEffect(()=>{
    if(primary===props.device) setOpen(true);
  },[primary,props.device]);
  const title = t(names[props.device]);
  const label = (locale === "fr" ? "Vue rapprochée · " : "Close-up · ") + title;
  return (
    <>
      <button type="button" onClick={() => setOpen(true)} title={label} aria-label={label}
        aria-haspopup="dialog" data-testid={"inspect-" + props.device}>
        <svg width="16" height="16" viewBox="0 0 20 20" fill="none" stroke="currentColor" strokeWidth="1.7" aria-hidden>
          <circle cx="8" cy="8" r="6" /><path d="M12 12l6 6M5 8h6M8 5v6" />
        </svg>
      </button>
      {open && createPortal(
        <InstrumentDialog {...props} title={title} onClose={() => setOpen(false)} />,
        document.body,
      )}
    </>
  );
}

function InstrumentDialog({
  title, device, widget, slots, grinder, draft, busy, onStart, onSeal, onMove, onClose,
}: Props & { title: string; onClose: () => void }) {
  const { t, locale } = useI18n();
  const fr = locale === "fr";
  const dialog = useRef<HTMLDialogElement>(null);
  useEffect(() => {
    const node = dialog.current!;
    node.showModal();
    return () => node.close();
  }, []);
  const tool = widget.tool;
  const state = tool?.quechersState;
  const contents = tool && vesselContents(tool);
  const remaining = device === "ice_bath" ? 0 : widget[`${device}RunRemainingMs`] ?? 0;
  const duration = device === "ice_bath" ? 0 : widget[`${device}RunDurationMs`] ?? 0;
  const running = remaining > 0;
  const locked = busy || running;
  const allowed = device === "grinder" ? grinder.grinderCanAttempt
    : device === "centrifuge" ? widget.centrifugeCanStart
    : device === "vortex" && tool && state?.isUsable !== false;
  const disabled = locked || !allowed;
  const start = device === "grinder" ? t("grinder.start")
    : device === "centrifuge" ? t("centrifuge.start") : t("vortex.start");
  const temperature = device === "grinder" ? grinder.grinderLoadedLotTemperatureC : state?.temperatureC;
  const status = device === "grinder" ? grinder.grinderDisplayLabel
    : device === "ice_bath" ? (tool ? t("iceBath.chilling") : t("iceBath.idle"))
    : running ? (device === "vortex" ? t("vortex.mixing") : t("centrifuge.separating"))
    : state?.isUsable === false ? (fr ? "Échantillon inutilisable" : "Unusable sample")
    : !tool ? t("vortex.awaitingTube")
    : device === "centrifuge" && !allowed ? (fr ? "Cycle indisponible" : "Cycle unavailable")
    : t("equipment.ready");
  const choices = device === "grinder" ? [] : slots.filter(slot =>
    tool ? !slot.tool && !slot.surfaceProduceLots?.length
      : slot.tool?.isDraggable && slot.tool.allowedDropTargets.includes(`${device}_widget`),
  );

  function transfer(slot: BenchSlot, sample: BenchToolInstance) {
    if (device === "grinder" || locked) return;
    const entity = {
      entityId: sample.id, entityKind: "tool" as const, toolId: sample.toolId,
      toolType: sample.toolType, allowedDropTargets: sample.allowedDropTargets,
    };
    const command = tool
      ? resolveToolDropCommand({ ...entity, sourceId: device, sourceKind: device },
          { kind: "workbench_slot", slotId: slot.id })
      : resolveToolDropCommand({ ...entity, sourceId: slot.id, sourceSlotId: slot.id, sourceKind: "workbench" },
          { kind: device });
    if (command) onMove(command.payload);
  }

  return (
    <dialog ref={dialog} aria-label={title} className="instrument-view" data-device={device}
      onMouseDown={event => event.stopPropagation()}
      onCancel={event => { event.preventDefault(); onClose(); }}
      onClick={event => { if (event.target === event.currentTarget) onClose(); }}>
      <section>
        <header>
          <h2>{title}</h2>
          <button type="button" onClick={onClose}>{fr ? "Retour à la paillasse" : "Back to bench"}　×</button>
        </header>
        <div className="instrument-stage">
          <TubeCapContext.Provider value={onSeal && tool?.canSeal ? {
            toggle: onSeal, disabled: locked,
            label: tool.isSealed ? (fr ? "Ouvrir" : "Open") : (fr ? "Fermer" : "Close")
          } : null}>
          <div className="instrument-optics" data-running={running}>
            {device === "centrifuge" && <CentrifugeIllustration hasTube={!!tool} isRunning={running}
              tool={tool} speed={widget.centrifugeSpeedRpm}
              separationProgress={state?.separationProgress ?? 0} startLabel={start}
              onStartClick={onStart} startDisabled={disabled} />}
            {device === "vortex" && <VortexMixerIllustration hasTool={!!tool} isRunning={running}
              tool={tool} startLabel={start} onStartClick={onStart} startDisabled={disabled} />}
            {device === "grinder" && <CryogenicGrinderIllustration status={grinder.grinderStatus}
              temperatureC={temperature} powerButtonLabel={start} onPowerClick={onStart} powerButtonDisabled={disabled} />}
            {device === "ice_bath" && <IceBathIllustration tool={tool} hasTube={!!tool} />}
          </div>
          </TubeCapContext.Provider>
          <aside>
            <div className="instrument-readout">
              <strong role="status">{status}</strong>
              {running && <><progress value={Math.max(0, duration - remaining)} max={duration || remaining} />
                <output>{(remaining / 1000).toFixed(1)} s</output></>}
              {temperature != null && <output>{temperature.toFixed(1)} °C</output>}
              {device === "centrifuge" && state && <output>
                {fr ? "Séparation" : "Separation"} · {Math.round(state.separationProgress * 100)} %
              </output>}
              {device === "grinder" && <output>{grinder.grinderInfoLine1} {grinder.grinderInfoLine1Right}<br/>
                {grinder.grinderInfoLine2} {grinder.grinderInfoLine2Right}</output>}
            </div>
            {tool && <div className="instrument-sample" key={tool.id}>
              <b>{tool.fieldLabelText || tool.labels?.[0]?.text || tool.label}</b>
              {tool.liquids.map(liquid => <p key={liquid.id}>{liquid.name} · {liquid.volume_ml.toFixed(2)} mL</p>)}
              {!!contents?.suspended && <p>Suspension · {contents.suspended.toFixed(2)} g</p>}
              {!!contents?.pellet && <p>{fr ? "Culot" : "Pellet"} · {contents.pellet.toFixed(2)} g</p>}
              {!!tool.powderMassG && <p>{fr ? "Poudre" : "Powder"} · {tool.powderMassG.toFixed(2)} g</p>}
            </div>}
            {onStart && <button className="cycle-start" type="button" data-testid="cycle-start"
              disabled={disabled} onClick={onStart}>{running ? status : start}</button>}
            {device === "grinder"
              ? <GrinderControls grinder={grinder} slots={slots} busy={locked} draft={draft} onMove={onMove} />
              : <div className="instrument-stations">
                <h3>{tool ? (fr ? "Reposer sur" : "Return to") : (fr ? "Charger depuis" : "Load from")}</h3>
                {choices.map(slot => <button key={slot.id} type="button" disabled={locked || tool?.isDraggable === false}
                  data-testid={(tool ? "unload-" : "load-") + slot.id}
                  onClick={() => transfer(slot, tool ?? slot.tool!)}>
                  {slot.label}{slot.tool && " · " + (slot.tool.fieldLabelText || slot.tool.label)}
                </button>)}
                {!choices.length && <p>{tool ? (fr ? "Libère un poste sur la paillasse." : "Free a station on the bench.")
                  : (fr ? "Place un tube compatible sur la paillasse." : "Place a compatible tube on the bench.")}</p>}
              </div>}
          </aside>
        </div>
      </section>
    </dialog>
  );
}

function GrinderControls({ grinder, slots, busy, draft, onMove }:
  Pick<Props, "grinder" | "slots" | "busy" | "draft" | "onMove">) {
  const { locale, t } = useI18n();
  const fr = locale === "fr";
  const dosing = grinder.pendingGrinderDropDraft;
  const locked = busy || !!dosing;
  const available = slots.flatMap(slot => {
    const lots = slot.tool?.isSealed ? [] : slot.tool?.produceLots ?? slot.surfaceProduceLots ?? [];
    return lots.filter(lot => lot.isDraggable && lot.allowedDropTargets.includes("grinder_widget"))
      .map(lot => ({ slot, lot }));
  });

  return (
    <div className="instrument-stations">
      {grinder.grinderProduceLots.map(lot => {
        const payload: ProduceDragPayload = {
          entityKind: "produce", produceLotId: lot.id, produceType: lot.produceType,
          sourceId: lot.id, sourceKind: "grinder", allowedDropTargets: lot.allowedDropTargets,
        };
        const destinations = slots.filter(slot => slot.tool && lot.isDraggable &&
          canResolveActiveDragOnTool(payload, { tool: slot.tool, parentDropTargetTypes: slot.dropTargetTypes ?? [] }));
        return (
          <div className="instrument-sample" key={lot.id}>
            <b>{lot.label} · {lot.totalMassG.toFixed(1)} g</b>
            {destinations.map(slot => <button key={slot.id} type="button" disabled={locked}
              data-testid={"collect-" + slot.id}
              onClick={() => {
                const move = resolveProduceMoveObjectPayload(payload, { kind: "workbench_tool", slotId: slot.id });
                if (move) onMove(move);
              }}>
              {fr ? "Récupérer" : "Collect"} · {slot.label} · {slot.tool?.label}
            </button>)}
          </div>
        );
      })}
      {!available.length && !grinder.grinderProduceLots.length &&
        <p>{fr ? "Place un lot sur la paillasse pour le charger." : "Place a lot on the bench to load it."}</p>}
      {available.map(({ slot, lot }) => (
        <button type="button" key={lot.id} disabled={locked} data-testid={"grind-" + slot.id}
          onClick={() => {
            const move = resolveProduceMoveObjectPayload({
              entityKind: "produce", produceLotId: lot.id, produceType: lot.produceType,
              sourceId: lot.id, sourceKind: "workbench", sourceSlotId: slot.id,
              allowedDropTargets: lot.allowedDropTargets,
            }, { kind: "workspace_widget", widgetId: "grinder" });
            if (move) onMove(move);
          }}>{fr ? "Charger" : "Load"} · {slot.label} · {lot.label}</button>
      ))}
      {grinder.grinderLiquids.map(item => <p key={item.id}>{item.name} · {item.volume_ml.toFixed(1)} g</p>)}
      {dosing ? <DropDraftCard title={dosing.title} confirmLabel={dosing.confirmLabel}
        fields={dosing.fields} onCancel={() => draft.setPendingDropDraft(null)}
        onConfirm={draft.handleConfirmDropDraft} onChangeField={draft.handleUpdateDropDraftField} />
        : <button type="button" disabled={locked} data-testid="dose-ice"
            onClick={() => grinder.handleOpenGrinderLiquidDraft("dry_ice_pellets")}>
            + {t("draft.dryIceFallback")}
          </button>}
    </div>
  );
}
