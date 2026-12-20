type Point = { x: number; y: number };

export function equipmentSpace(
  surface: HTMLElement | null,
  width: number,
  height: number,
  preferred: Point,
  stationToPlace?: HTMLElement,
): Point {
  // The placement API stores whole pixels. Round occupied areas outwards
  // before searching so a fractional edge never consumes the reserved gap.
  const origin = { x: Math.round(preferred.x), y: Math.round(preferred.y) };
  if (!surface?.clientWidth) return origin;
  const objects = Array.from(
    surface.querySelectorAll<HTMLElement>(
      stationToPlace
        ? ':scope > [data-workspace-drop-exclude]:not([data-object="workbench"])'
        : ":scope > [data-workspace-drop-exclude]",
    ),
    (node) => ({
      left: node.offsetLeft,
      top: node.offsetTop,
      right: node.offsetLeft + node.offsetWidth,
      bottom:
        node.offsetTop +
        Math.max(node.offsetHeight, node.dataset.object === "lims" ? 930 : 0),
    }),
  );
  // A station can extend beyond the footprint of its original bench.
  const bounds = surface.getBoundingClientRect();
  for (const station of surface.querySelectorAll(".station")) {
    if (station === stationToPlace) continue;
    const rect = station.getBoundingClientRect();
    objects.push({
      left: Math.floor(rect.left - bounds.left),
      top: Math.floor(rect.top - bounds.top),
      right: Math.ceil(rect.right - bounds.left),
      bottom: Math.ceil(rect.bottom - bounds.top),
    });
  }
  const gap = stationToPlace ? 8 : 18;
  const xs = [
    origin.x,
    gap,
    surface.clientWidth - width - gap,
    ...objects.flatMap((o) => [o.right + gap, o.left - width - gap, o.left]),
  ];
  const ys = [origin.y, gap, ...objects.map((o) => o.bottom + gap)];
  let nearest = origin;
  let distance = Infinity;
  for (const x of xs)
    for (const y of ys) {
      if (x < 0 || y < 0 || x + width > surface.clientWidth) continue;
      if (
        objects.some(
          (o) =>
            x < o.right + gap &&
            x + width + gap > o.left &&
            y < o.bottom + gap &&
            y + height + gap > o.top,
        )
      )
        continue;
      const d = Math.hypot(x - preferred.x, y - preferred.y);
      if (d < distance) {
        nearest = { x, y };
        distance = d;
      }
    }
  return nearest;
}
