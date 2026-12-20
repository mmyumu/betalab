"use client";

import { useEffect, useRef, useState } from "react";
import { useI18n } from "@/lib/i18n";

type Marker = { node: HTMLElement; label: string; x: number; y: number; w: number; h: number };

export function RoomNavigation() {
  const { locale } = useI18n();
  const fr = locale === "fr";
  const nav = useRef<HTMLDivElement>(null);
  const [open, setOpen] = useState(false);
  const [markers, setMarkers] = useState<Marker[]>([]);

  useEffect(() => {
    const world = nav.current?.parentElement;
    const surface = world?.querySelector<HTMLElement>(".room-surface");
    if (!world || !surface) return;
    let start: { x: number; y: number; pointer: number } | null = null;
    const down = (e: PointerEvent) => {
      if (e.target !== surface || e.button !== 0 || e.pointerType === "touch") return;
      surface.setPointerCapture(e.pointerId);
      start = { x: e.clientX + world.scrollLeft, y: e.clientY + world.scrollTop, pointer: e.pointerId };
      surface.dataset.panning = "true";
    };
    const move = (e: PointerEvent) => {
      if (!start || start.pointer !== e.pointerId) return;
      world.scrollLeft = start.x - e.clientX;
      world.scrollTop = start.y - e.clientY;
    };
    const end = () => {
      start = null;
      delete surface.dataset.panning;
    };
    const scroll = () => {
      world.style.setProperty("--shelf-shift", -Math.min(242, world.scrollTop) + "px");
    };
    scroll();
    world.addEventListener("scroll", scroll, { passive: true });
    surface.addEventListener("pointerdown", down);
    surface.addEventListener("pointermove", move);
    surface.addEventListener("lostpointercapture", end);
    return () => {
      world.removeEventListener("scroll", scroll);
      surface.removeEventListener("pointerdown", down);
      surface.removeEventListener("pointermove", move);
      surface.removeEventListener("lostpointercapture", end);
    };
  }, []);

  useEffect(() => {
    const world = nav.current?.parentElement;
    const surface = world?.querySelector<HTMLElement>(".room-surface");
    if (!open || !world || !surface) return;
    const measure = () => {
      const area = surface.getBoundingClientRect();
      const nodes = surface.querySelectorAll<HTMLElement>(".lab-object:not([data-object=workbench]), .station, [data-testid=workbench-header][aria-expanded=false]");
      setMarkers(Array.from(nodes, node => {
        const box = node.getBoundingClientRect();
        const label = node.querySelector(".station-grip, [data-widget-drag-handle]")?.textContent ?? node.textContent;
        return {
          node, label: label?.replace(/[⠿▾+]/g, "").trim() || node.dataset.object || "",
          x: (box.left - area.left) / world.scrollWidth,
          y: (box.top - area.top) / world.scrollHeight,
          w: box.width / world.scrollWidth,
          h: box.height / world.scrollHeight,
        };
      }));
    };
    measure();
    const observer = new MutationObserver(measure);
    observer.observe(surface, { subtree: true, childList: true, attributes: true, attributeFilter: ["style"] });
    const close = (e: KeyboardEvent) => { if (e.key === "Escape") setOpen(false); };
    window.addEventListener("keydown", close);
    window.addEventListener("resize", measure);
    return () => {
      observer.disconnect();
      window.removeEventListener("keydown", close);
      window.removeEventListener("resize", measure);
    };
  }, [open]);

  function reveal(node: HTMLElement) {
    setOpen(false);
    const target = node.querySelector<HTMLElement>(".station-grip") ?? node;
    if (target === node) target.tabIndex = -1;
    target.focus({ preventScroll: true });
    node.scrollIntoView({ block: "center", inline: "center" });
    node.animate?.([{ outline: "3px solid #78fdda" }, { outline: "3px solid transparent" }], 1500);
  }

  const find = fr ? "Retrouver un équipement" : "Find equipment";
  return (
    <div className="room-navigation" ref={nav}>
      <button type="button" aria-expanded={open} onClick={() => setOpen(!open)}>
        <svg width="16" height="16" fill="none" stroke="currentColor" strokeWidth="1.5" viewBox="0 0 20 20" aria-hidden>
          <path d="M2 5l5-3 6 3 5-3v13l-5 3-6-3-5 3zM7 2v13m6-10v13" />
        </svg>
        {fr ? "Plan du labo" : "Lab map"}
      </button>
      {open && <div className="room-map">
        <div>
          {markers.map(({ node, label, x, y, w, h }, index) =>
            <button type="button" key={index} title={label} style={{
              left: x * 100 + "%", top: y * 100 + "%", width: w * 100 + "%", height: h * 100 + "%",
            }} onClick={() => reveal(node)}>{label}</button>)}
        </div>
        <select aria-label={find} defaultValue="" onChange={event => {
          const marker = markers[Number(event.currentTarget.value)];
          if (marker) reveal(marker.node);
        }}>
          <option value="" disabled>{find}</option>
          {markers.map(({ label }, index) =>
            <option key={index} value={index}>{label}</option>)}
        </select>
        <p>{fr ? "Choisis un poste ou fais glisser le fond pour te déplacer." : "Select a station or drag the background to move around."}</p>
      </div>}
    </div>
  );
}
