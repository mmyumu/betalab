import {
  mound,
  freeSurface,
  outline,
  rad,
  sizes,
  type Kind,
  type Point,
} from "./pouring";

export type Vessel = {
  kind: Kind;
  liquid: number;
  powder: number;
  /** Matrix mass in grams. Suspended material contributes to liquid at 1 g/mL. */
  suspended?: number;
  pellet?: number;
  capacity: number;
  name: string;
  color: string;
  sealed: boolean;
  id: string;
  slot: string;
};
export const occupiedVolume = (v: Vessel) =>
  v.liquid + 2 * v.powder + (v.pellet ?? 0);

type Pen = CanvasRenderingContext2D;

function ellipse(
  c: Pen,
  x: number,
  y: number,
  w: number,
  h: number,
  fill: string | CanvasGradient,
  stroke = "transparent",
) {
  c.beginPath();
  c.ellipse(x, y, w, h, 0, 0, Math.PI * 2);
  c.fillStyle = fill;
  c.fill();
  c.strokeStyle = stroke;
  c.stroke();
}

function path(points: Point[]) {
  const shape = new Path2D();
  points.forEach(([x, y]) => shape.lineTo(x, y));
  shape.closePath();
  return shape;
}

function contents(
  c: Pen,
  v: Vessel,
  angle: number,
  fraction: number,
  dry: boolean,
  t: number,
  agitation: number,
  lean = 0,
) {
  if (fraction <= 0) return;
  const slope = dry ? Math.min(angle, 29) : lean;
  const pile = dry && angle === 0 && !v.liquid ? mound(v.kind, fraction) : null;
  const level =
    pile?.level ?? freeSurface(outline(v.kind, angle - slope), fraction);
  c.save();
  c.rotate(slope * rad);
  const fill = c.createLinearGradient(0, level, 0, level + 210);
  fill.addColorStop(0, dry ? "#ffe4a0" : v.color);
  fill.addColorStop(0.08, dry ? "#edb573" : v.color + "c9");
  fill.addColorStop(1, dry ? "#ac6337" : "#094771");
  c.beginPath();
  for (let i = -320; i <= 320; i += 2) {
    const wave = dry
      ? Math.sin(i * 37) * 1.3
      : Math.sin(i * 0.05 + t * 4) * (1 + agitation * 4);
    c.lineTo(
      i,
      level + wave + Math.abs(i + sizes[v.kind].neck) * (pile?.slope ?? 0),
    );
  }
  c.lineTo(320, 320);
  c.lineTo(-320, 320);
  c.closePath();
  c.fillStyle = fill;
  c.fill();
  c.strokeStyle = dry ? "#fff1c4" : "#ddffff";
  c.lineWidth = 2;
  c.stroke();
  c.clip();
  if (dry) {
    for (let i = 1; i < 9500; i++) {
      c.fillStyle = i % 2 ? "#78351150" : "#fff7c599";
      c.fillRect(Math.sin(i * 234) * 310, Math.sin(i * 397) * 310, 1.8, 1.5);
    }
  } else {
    for (let i = 0; i < 94; i++) {
      ellipse(
        c,
        Math.sin(i * 43) * 280,
        level + 260 - ((i * 79 + t * (8 + (i % 7))) % 260),
        0.6 + (i % 3) * 0.45,
        1.5,
        "#defaff7a",
      );
    }
  }
  c.restore();
}

function glass(
  c: Pen,
  v: Vessel,
  x: number,
  y: number,
  a: number,
  time: number,
  agitation: number,
  lean = 0,
) {
  const { r, h, neck } = sizes[v.kind];
  const body = path(outline(v.kind, a));
  c.save();
  c.translate(x, y);
  c.save();
  c.clip(body);
  c.fillStyle = "#caffff10";
  c.fillRect(-400, -400, 800, 800);
  if (v.liquid)
    contents(
      c,
      v,
      a,
      occupiedVolume(v) / v.capacity,
      false,
      time,
      agitation,
      lean,
    );
  contents(c, v, a, (2 * v.powder + (v.pellet ?? 0)) / v.capacity, true, time, agitation);
  c.rotate(a * rad);
  c.translate(-neck, 0);
  const sheen = c.createLinearGradient(-r, 0, r, 0);
  for (const [offset, opacity] of [
    [0, 0.76],
    [0.035, 0.13],
    [0.08, 0.46],
    [0.13, 0.14],
    [0.17, 0.54],
    [0.2, 0.09],
    [0.43, 0],
    [0.75, 0.02],
    [0.84, 0.25],
    [0.86, 0.05],
    [0.96, 0.6],
    [1, 0.1],
  ]) {
    sheen.addColorStop(offset, `rgba(219,252,255,${opacity})`);
  }
  c.fillStyle = sheen;
  c.fillRect(-r, 0, r * 2, h);
  c.fillStyle = "#e9ffffbc";
  c.font = "bold 10px monospace";
  for (let i = 0; i <= 20; i++) {
    const py =
      h -
      (v.kind === "tube" ? 49 : 14) -
      (i * (h - (v.kind === "tube" ? 91 : 60))) / 20;
    c.fillRect(r * 0.21, py, i % 5 ? 7 : 16, i % 5 ? 1 : 1.6);
    if (i % 5 === 0 && i)
      c.fillText(String((i * v.capacity) / 20), r * 0.21 + 19, py + 4);
  }
  c.restore();
  c.lineJoin = "round";
  c.lineWidth = 2.3;
  c.strokeStyle = "#c7ffffaf";
  c.stroke(body);
  c.rotate(a * rad);
  c.translate(-neck, 0);
  for (const py of [23, 15, 7])
    ellipse(c, 0, py, neck + 2, 5, "#acdeee21", "#dcffff7a");
  ellipse(c, 0, 0, neck + 3, 7, "#092a40a0", "#eaffff");
  ellipse(c, 0, 0, neck - 2, 4, "#05192899", "#9dced8");
  if (v.sealed) {
    c.fillStyle = "#2686af";
    c.fillRect(-neck - 5, -8, 2 * neck + 10, 34);
    for (let i = -neck; i < neck; i += 4) {
      c.fillStyle = "#99cced";
      c.fillRect(i, -7, 1, 31);
    }
  }
  c.restore();
}

export function paint(
  c: Pen,
  source: Vessel,
  target: Vessel,
  angle: number,
  rate: number,
  t: number,
  lean = 0,
) {
  c.clearRect(0, 0, 840, 520);
  const axis = 511,
    floor = 456;
  const { neck, h } = sizes[target.kind];
  const top = floor - h;
  const lift = Math.min(1, Math.max(0, (angle - 43) / 9));
  const x = axis - (1 - lift) * 140,
    y = 178 + (1 - lift) * 10;
  const glow = c.createRadialGradient(axis, floor, 5, axis, floor, 157);
  glow.addColorStop(0, "#36edd682");
  glow.addColorStop(1, "#63ffff00");
  ellipse(c, axis, floor, 163, 36, glow);
  ellipse(c, axis, floor + 9, 122, 21, "#081523", "#38516a");
  ellipse(c, axis, floor + 5, 122, 20, "#0e3344", "#47e6d6");
  ellipse(c, axis, floor, 122, 20, "#274656", "#86b6bb");
  ellipse(c, axis, floor, 110, 16, "#122835", "#63808a");
  ellipse(c, axis, floor, 73, 10, "#03141e9a");
  if (rate > 0 && lift === 1) {
    const dry = !source.liquid;
    const bottom =
      top +
      (dry && !target.liquid
        ? mound(target.kind, (2 * target.powder) / target.capacity).level
        : freeSurface(
            outline(target.kind, 0),
            occupiedVolume(target) / target.capacity,
          ));
    if (!dry) {
      c.beginPath();
      c.moveTo(x, y);
      c.quadraticCurveTo(axis + 9, y + 10, axis, bottom);
      c.lineWidth = 3 + rate * 8;
      c.strokeStyle = source.color;
      c.stroke();
      c.lineWidth = 1.6;
      c.strokeStyle = "#ffffffaa";
      c.stroke();
    }
    for (let i = 0; i < (dry ? 170 : 26) * rate; i++) {
      const progress = (t * 3 + i * 0.618) % 1;
      ellipse(
        c,
        axis + Math.sin(i * 14) * (dry ? 11 : 5) * progress,
        y + progress ** 2 * (bottom - y),
        1.6,
        2.2,
        dry ? "#ffdb93" : "#d5ffff",
      );
    }
  }
  glass(c, target, axis + neck, top, 0, t, rate);
  c.save();
  c.translate(x, y);
  const scale = 1 - Math.max(0, angle - 85) * 0.0088;
  c.scale(scale, scale);
  glass(c, source, 0, 0, angle, t, rate, lean);
  c.restore();
}

export function paintStandingVessel(c: Pen, v: Vessel) {
  const { neck, h, r } = sizes[v.kind];
  const scale = Math.min(168 / (2 * r + 20), 240 / (h + 32));
  c.setTransform(1, 0, 0, 1, 0, 0);
  c.clearRect(0, 0, 180, 260);
  c.scale(scale, scale);
  glass(c, v, 90 / scale + neck, (260 / scale - h) / 2, 0, 0, 0);
}
