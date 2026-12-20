"use client";

import { StationContext } from "./station-context";
import { useContext, useCallback, useEffect, useRef } from "react";
import type { MouseEvent as ReactMouseEvent, ReactNode } from "react";

type FloatingWidgetProps = {
  children: ReactNode;
  id: string;
  isActive?: boolean;
  label: string;
  onDragStart: (widgetId: string, event: ReactMouseEvent<HTMLDivElement>) => void;
  onHeightChange?: (widgetId: string, height: number) => void;
  onNodeChange?: (widgetId: string, node: HTMLDivElement | null) => void;
  position: {
    width: number;
    x: number;
    y: number;
  };
  zIndex: number;
};

export function FloatingWidget({
  children,
  id,
  isActive = false,
  onDragStart,
  onHeightChange,
  onNodeChange,
  position,
  zIndex,
}: FloatingWidgetProps) {
  const stations=useContext(StationContext);
  const containerRef = useRef<HTMLDivElement | null>(null);
  const setContainerNode = useCallback(
    (node: HTMLDivElement | null) => {
      containerRef.current = node;
      onNodeChange?.(id, node);
    },
    [id, onNodeChange],
  );

  const moved = useRef(false);
  const handleMouseDown = (event: ReactMouseEvent<HTMLDivElement>) => {
    if(stations) return;
    const target = event.target as HTMLElement | null;
    moved.current = false;
    const body = target?.closest('[data-testid="basket-open-button"], [data-testid="trash-dropzone"], [data-testid$="-illustration"]');
    if (body && id !== "workbench" && id !== "rack" &&
        !target?.closest('svg button, [draggable="true"], [data-debug-kind="tool"], [role="dialog"]') &&
        event.button === 0) {
      const start = { x: event.clientX, y: event.clientY };
      const cleanup = () => {
        window.removeEventListener("mousemove", track, true);
        window.removeEventListener("mouseup", cleanup);
        window.removeEventListener("blur", cleanup);
      };
      const track = (move: MouseEvent) => {
        if (Math.hypot(move.clientX - start.x, move.clientY - start.y) <= 5) return;
        cleanup();
        moved.current = true;
        onDragStart(id, event);
      };
      // The new drag listener can handle this same move in the bubbling phase.
      window.addEventListener("mousemove", track, true);
      window.addEventListener("mouseup", cleanup);
      window.addEventListener("blur", cleanup);
      return;
    }
    if (!target?.closest('[data-widget-drag-handle="true"]')) {
      return;
    }
    if (
      target.closest(
        'button, input, textarea, select, option, a, label, [role="button"], [contenteditable="true"], [data-no-widget-drag="true"]',
      )
    ) {
      return;
    }

    onDragStart(id, event);
  };

  useEffect(() => {
    const node = containerRef.current;
    if (!node || !onHeightChange) {
      return;
    }

    const reportHeight = () => {
      onHeightChange(id, node.getBoundingClientRect().height);
    };

    reportHeight();

    if (typeof ResizeObserver === "undefined") {
      return;
    }

    const observer = new ResizeObserver(() => {
      reportHeight();
    });
    observer.observe(node);

    return () => {
      observer.disconnect();
    };
  }, [id, onHeightChange]);

  return (
    <div
      className="absolute lab-object"
      data-object={id}
      data-seat={stations?.indexOf(id)}
      data-drawer-side={position.x > 400 ? "left" : "right"}
      data-moving={isActive}
      data-tutorial-anchor={`widget-${id}`}
      data-workspace-drop-exclude="true"
      data-testid={`widget-${id}`}
      onMouseDown={handleMouseDown}
      onClickCapture={event => {
        if (moved.current && event.detail > 0) {
          event.preventDefault();
          event.stopPropagation();
          moved.current = false;
        }
      }}
      ref={setContainerNode}
      style={{
        left: position.x,
        top: position.y,
        width: position.width,
        zIndex,
      }}
    >
      <div
        className={`relative select-none ${
          isActive ? "drop-shadow-[0_26px_44px_rgba(15,23,42,0.18)]" : ""
        }`}
      >
        {children}
      </div>
    </div>
  );
}
