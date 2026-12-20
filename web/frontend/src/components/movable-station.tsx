"use client";

import { useCallback, useLayoutEffect, useRef, useState, type ReactNode } from "react";
import { useI18n } from "@/lib/i18n";
import { readBenchToolDragPayload } from "@/lib/workbench-dnd";
import { equipmentSpace } from "@/lib/equipment-space";

type Offset = { x: number; y: number };
const home = { x: 0, y: 0 };

function readOffset(key?: string): Offset {
  if (key) {
    try {
      const point = JSON.parse(localStorage.getItem(key) ?? "null");
      if (Number.isFinite(point?.x) && Number.isFinite(point?.y)) return point;
    } catch { /* Storage is optional in private windows. */ }
  }
  return home;
}

export function MovableStation({ experimentId, id, label, disabled, title, children }: {
  experimentId?: string;
  id: string;
  label: string;
  disabled: boolean;
  title: ReactNode;
  children: ReactNode;
}) {
  const { locale } = useI18n();
  const key = experimentId && "betalab:station:" + experimentId + ":" + id;
  const node = useRef<HTMLElement>(null);
  const drag = useRef<Offset | null>(null);
  const [offset, setOffset] = useState(() => readOffset(key));
  const automatic = useRef(offset === home);
  const [moving, setMoving] = useState(false);
  const fr = locale === "fr";
  const reset = fr ? "Replacer sur la paillasse" : "Return to bench";
  const hint = fr ? "Déplacer par glissement ou avec les flèches" : "Drag or use arrow keys to move";

  const place = useCallback((point: Offset, save = false) => {
    if (!node.current) return;
    const element = node.current;
    const surface = element.closest<HTMLElement>(".room-surface");
    if (!surface) return;
    const area = surface.getBoundingClientRect();
    const box = element.getBoundingClientRect();
    // Recover the grid origin even if the bench has moved since pointerdown.
    const left = box.left - area.left - (parseFloat(element.style.left) || 0);
    const top = box.top - area.top - (parseFloat(element.style.top) || 0);
    if (save) automatic.current = false;
    // Adding another row can put a station underneath existing equipment.
    // Keep an untouched station clear as the contents above it change height.
    if (automatic.current && !drag.current && element.matches(":nth-child(n+3)")) {
      const position = equipmentSpace(surface, box.width, box.height, { x: left, y: top }, element);
      point = { x: position.x - left, y: position.y - top };
    }
    const next = {
      x: Math.round(Math.max(0, Math.min(area.width - box.width, left + point.x)) - left),
      y: Math.round(Math.max(0, top + point.y) - top),
    };
    setOffset(old => old.x === next.x && old.y === next.y ? old : next);
    if (save && key) {
      try { localStorage.setItem(key, JSON.stringify(next)); } catch { /* Session only. */ }
    }
  }, [key]);

  useLayoutEffect(() => {
    const element = node.current;
    const surface = element?.closest(".room-surface");
    const bench = element?.closest(".lab-object");
    if (!element || !surface || !bench || typeof ResizeObserver === "undefined") return;
    const constrain = () => {
      if (!drag.current) place({
        x: parseFloat(element.style.left) || 0,
        y: parseFloat(element.style.top) || 0,
      });
    };
    const observer = new ResizeObserver(constrain);
    observer.observe(surface);
    observer.observe(bench);
    const movement = new MutationObserver(constrain);
    movement.observe(bench, { attributes: true, attributeFilter: ["style"] });
    return () => { observer.disconnect(); movement.disconnect(); };
  }, [place]);

  // Dropping glass on bare counter repositions the station. Occupied targets
  // keep their own native drop handlers (rack, instruments, pouring, etc.).
  useLayoutEffect(() => {
    const element = node.current;
    const surface = element?.closest<HTMLElement>(".room-surface");
    if (!element || !surface || disabled) return;
    let grip: Offset | null = null;
    const begin = (event: DragEvent) => {
      if (!(event.target instanceof Element) || !event.target.matches('[data-testid^="bench-tool-card-"]')) return;
      const rect = element.getBoundingClientRect();
      grip = { x: event.clientX - rect.left, y: event.clientY - rect.top };
    };
    const over = (event: DragEvent) => {
      if (grip && event.target === surface) event.preventDefault();
    };
    const drop = (event: DragEvent) => {
      if (!grip || event.target !== surface || !event.dataTransfer ||
        readBenchToolDragPayload(event.dataTransfer)?.sourceSlotId !== id) return;
      event.preventDefault();
      const rect = element.getBoundingClientRect();
      place({
        x: (parseFloat(element.style.left) || 0) + event.clientX - rect.left - grip.x,
        y: (parseFloat(element.style.top) || 0) + event.clientY - rect.top - grip.y,
      }, true);
      grip = null;
    };
    const end = () => { grip = null; };
    element.addEventListener("dragstart", begin);
    element.addEventListener("dragend", end);
    surface.addEventListener("dragover", over);
    surface.addEventListener("drop", drop);
    return () => {
      element.removeEventListener("dragstart", begin);
      element.removeEventListener("dragend", end);
      surface.removeEventListener("dragover", over);
      surface.removeEventListener("drop", drop);
    };
  }, [id, place, disabled]);

  return (
    <article ref={node} className="station" data-lifted={moving}
      style={{ left: offset.x, top: offset.y }}>
      <div className="station-title">
        <button type="button" className="station-grip" title={hint}
          aria-label={hint + " · " + label} data-testid={"move-" + id} disabled={disabled}
          onPointerDown={event => {
            if (event.button !== 0 || drag.current) return;
            event.currentTarget.setPointerCapture(event.pointerId);
            const area = node.current!.closest(".room-surface")!.getBoundingClientRect();
            drag.current = { x: event.clientX - area.left - offset.x, y: event.clientY - area.top - offset.y };
            setMoving(true);
          }}
          onPointerMove={event => {
            if (!drag.current || !event.currentTarget.hasPointerCapture(event.pointerId)) return;
            const area = node.current!.closest(".room-surface")!.getBoundingClientRect();
            place({ x: event.clientX - area.left - drag.current.x, y: event.clientY - area.top - drag.current.y });
          }}
          onLostPointerCapture={() => {
            drag.current = null;
            setMoving(false);
            place(offset, true);
          }}
          onKeyDown={event => {
            const step = event.shiftKey ? 40 : 10;
            const moves: Record<string, Offset> = {
              ArrowLeft: { ...offset, x: offset.x - step },
              ArrowRight: { ...offset, x: offset.x + step },
              ArrowUp: { ...offset, y: offset.y - step },
              ArrowDown: { ...offset, y: offset.y + step },
              Home: home,
            };
            if (!moves[event.key]) return;
            event.preventDefault();
            place(moves[event.key], true);
          }}>
          <span aria-hidden>⠿</span> {label}
        </button>
        {(offset.x !== 0 || offset.y !== 0) && !moving &&
          <button type="button" title={reset} aria-label={reset + " · " + label}
            onClick={() => place(home, true)}>↶</button>}
        {title}
      </div>
      {children}
    </article>
  );
}
