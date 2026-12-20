export type Kind = "vial" | "tube" | "jar";
export type Point = [number, number];
export const sizes = {
  tube: { r: 54, neck: 54, h: 252 },
  jar: { r: 91, neck: 75, h: 205 },
  vial: { r: 53, neck: 34, h: 158 },
};
export const rad = Math.PI / 180;

// Local origin at the lower lip. Gravity points along positive screen Y.
export function outline(kind: Kind, angle: number): Point[] {
  const { r, neck, h } = sizes[kind];
  const base = kind === "tube" ? 52 : 8;
  const profile: Point[] = [
    [neck, 0],
    [neck, 29],
    [r, 44],
    [r, h - base],
    [r - base, h],
    [base - r, h],
    [-r, h - base],
    [-r, 44],
    [-neck, 29],
    [-neck, 0],
  ];
  const c = Math.cos(angle * rad),
    s = Math.sin(angle * rad);
  return profile.map(([x, y]) => [
    (x - neck) * c - y * s,
    (x - neck) * s + y * c,
  ]);
}

export function submerged(points: Point[], y: number) {
  const result: Point[] = [];
  points.forEach(([ax, ay], i) => {
    const [bx, by] = points[(i + 1) % points.length];
    if (ay >= y) result.push([ax, ay]);
    if (ay >= y !== by >= y)
      result.push([ax + ((bx - ax) * (y - ay)) / (by - ay), y]);
  });
  return result;
}

export function area(points: Point[]) {
  return (
    Math.abs(
      points.reduce((sum, [x, y], i) => {
        const [u, v] = points[(i + 1) % points.length];
        return sum + x * v - y * u;
      }, 0),
    ) / 2
  );
}

export function freeSurface(points: Point[], fraction: number) {
  const ys = points.map((p) => p[1]);
  let low = Math.min(...ys),
    high = Math.max(...ys);
  const desired = area(points) * fraction;
  for (let i = 0; i < 18; i++) {
    const mid = (low + high) / 2;
    if (area(submerged(points, mid)) > desired) low = mid;
    else high = mid;
  }
  return (low + high) / 2;
}

export function flow(
  kind: Kind,
  fraction: number,
  angle: number,
  powder: boolean,
) {
  if (fraction <= 0) return 0;
  const head = -freeSurface(
    outline(kind, Math.max(0, angle - (powder ? 29 : 0))),
    fraction,
  );
  return Math.sqrt(Math.max(0, head) / 80);
}

// A piecewise shear preserves area on each side of the impact axis.
// In these coordinates the two faces of a pile share one horizontal level.
export function mound(kind: Kind, fraction: number) {
  const { neck, h, r } = sizes[kind];
  const slope = Math.min(
    Math.tan(29 * rad),
    (Math.max(0, 1 - fraction) * h) / (2 * r),
  );
  const points = outline(kind, 0);
  points.splice(5, 0, [-neck, h]);
  points.push([-neck, 0]);
  const profile: Point[] = points.map(([x, y]) => [
    x,
    y - Math.abs(x + neck) * slope,
  ]);
  return { profile, level: freeSurface(profile, fraction), slope };
}

// Damped motion of the liquid surface relative to gravity after a change of tilt.
export function settle(
  state: { lean: number; velocity: number },
  turn: number,
  dt: number,
) {
  state.velocity += turn * 2.7 - (96 * state.lean + 6 * state.velocity) * dt;
  state.lean = Math.min(9, Math.max(-9, state.lean + state.velocity * dt));
}
