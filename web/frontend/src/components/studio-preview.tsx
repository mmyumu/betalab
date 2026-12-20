"use client";

import { useEffect, useRef } from "react";
import { paint } from "@/lib/glass";
import { kit } from "@/lib/studio";

export function StudioPreview() {
  const ref = useRef<HTMLCanvasElement>(null);
  useEffect(() => {
    if (!ref.current || !window.CanvasRenderingContext2D) return;
    const c = ref.current.getContext("2d");
    if (!c) return;
    c.setTransform(2, 0, 0, 2, 0, 0);
    paint(c, { ...kit[0], liquid: 21 }, { ...kit[1], liquid: 11 }, 79, 0.64, 1);
  }, []);
  return (
    <canvas
      aria-hidden="true"
      ref={ref}
      width={1680}
      height={1040}
      className="pointer-events-none absolute right-0 top-0 hidden h-full w-[46%] object-contain lg:block"
    />
  );
}
