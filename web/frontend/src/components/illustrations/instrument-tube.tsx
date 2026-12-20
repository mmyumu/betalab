import { useId, createContext, useContext } from "react";
import { vesselContents } from "@/lib/vessel-contents";
import type { BenchToolInstance } from "@/types/workbench";

export const TubeCapContext = createContext<{
  toggle: () => void;
  disabled: boolean;
  label: string;
} | null>(null);

export function InstrumentTube({ tool }: { tool?: BenchToolInstance | null }) {
  const cap = useContext(TubeCapContext);
  const id = useId();
  const contents = tool && vesselContents(tool);
  const scale = 60 / Math.max(1, tool?.capacity_ml ?? 50);
  const solids = Math.min(60, scale * ((contents?.powder ?? 0) * 2 + (contents?.pellet ?? 0)));
  const liquid = Math.min(60 - solids, scale * (contents?.liquid ?? 0));
  const top = 70 - solids - liquid;
  const outline = "M-11 6 H11 V60 L0 72 L-11 60 Z";
  return (
    <g className="instrument-tube" key={tool?.id}>
      <defs>
        <clipPath id={id + "-inside"}><path d={outline} /></clipPath>
        <linearGradient id={id + "-glass"}>
          <stop stopColor="#9bcedf" stopOpacity=".75" />
          <stop offset=".18" stopColor="#ebffff" stopOpacity=".64" />
          <stop offset=".42" stopColor="#a0ddee" stopOpacity=".13" />
          <stop offset=".81" stopColor="#acf5ff" stopOpacity=".22" />
          <stop offset="1" stopColor="#ebffff" stopOpacity=".76" />
        </linearGradient>
      </defs>
      <g clipPath={`url(#${id}-inside)`}>
        {solids > 0 && <rect data-layer="solid" x="-11" y={70 - solids} width="22" height={solids + 2}
          fill={contents?.pellet ? "#936037" : "#f9c476"} />}
        {liquid > 0 && <g data-layer="liquid">
          <rect x="-11" y={top} width="22" height={liquid} fill={contents?.color} opacity=".84" />
          <ellipse cx="0" cy={top} rx="11" ry="2" fill={contents?.color} stroke="#fff9" strokeWidth=".7" />
        </g>}
      </g>
      <path d={outline} fill={`url(#${id}-glass)`} stroke="#bce6ed" strokeWidth="1.1" />
      <path d="M-7 12v41M10 19h-6m6 9h-3m3 9h-6m6 9h-3m3 9h-6" stroke="#fff" opacity=".8" />
      {tool?.isSealed
        ? <rect data-cap="closed" x="-13" width="26" height="10" rx="2" stroke="#045280" fill="#169fd4" />
        : <ellipse data-cap="open" cy="6" rx="11.5" ry="2.1" fill="#103344" stroke="#ddffff" />}
      {cap && <g transform={tool?.isSealed ? undefined : "translate(-36 18)"}
        role="button" aria-label={cap.label} aria-disabled={cap.disabled} data-testid="seal-tool"
        tabIndex={cap.disabled ? -1 : 0} style={{ cursor: cap.disabled ? "default" : "pointer", pointerEvents: "all" }}
        onClick={() => !cap.disabled && cap.toggle()}
        onKeyDown={event => {
          if (!cap.disabled && ["Enter", " "].includes(event.key)) {
            event.preventDefault();
            cap.toggle();
          }
        }}>
        <rect x="-16" y="-4" width="32" height="19" fill="transparent" />
        <rect x="-13" width="26" height="10" rx="2" fill="#1167b1" stroke="#034985" />
        <path d="M-11 1H12M-11 4H12M-11 7H12" stroke="#71b1ec" strokeDasharray="1 2" />
        <ellipse rx="13" ry="2.8" fill={tool?.isSealed ? "#3d90de" : "#143659"} stroke="#77baff" />
      </g>}
    </g>
  );
}
