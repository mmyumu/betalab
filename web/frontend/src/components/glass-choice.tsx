import { useEffect, useRef } from "react";
import { paintStandingVessel, type Vessel } from "@/lib/glass";

export function GlassChoice({ kind, label, capacity, disabled, onClick }: {
  kind: Vessel["kind"];
  label: string;
  capacity: number;
  disabled: boolean;
  onClick: () => void;
}) {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    if (!window.CanvasRenderingContext2D) return;
    const context = ref.current?.getContext("2d");
    if (context) paintStandingVessel(context, {
      kind, capacity, liquid: 0, powder: 0, sealed: false,
      color: "#43e9ff", name: label, id: kind, slot: "",
    });
  }, [kind, label, capacity]);
  return (
    <button type="button" disabled={disabled} onClick={onClick} aria-label={label}>
      <canvas ref={ref} width={180} height={260} data-glass={kind} aria-hidden />
      {label}
      <small>{capacity >= 1000 ? capacity / 1000 + " L" : capacity + " mL"}</small>
    </button>
  );
}
