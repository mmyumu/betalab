import { expect, it } from "vitest";
import { flow, freeSurface, area, outline, submerged } from "./pouring";

it("conserves cross-sectional area during rotation", () => {
  for (const kind of ["tube", "jar", "vial"] as const) {
    for (const angle of [0, 32, 89, 113]) {
      const vessel = outline(kind, angle);
      const level = freeSurface(vessel, 0.41);
      expect(area(submerged(vessel, level)) / area(vessel)).toBeCloseTo(
        0.41,
        4,
      );
    }
  }
});

it("requires the contents to reach the lip and accounts for friction", () => {
  expect(flow("tube", 0.5, 25, false)).toBe(0);
  expect(flow("tube", 0.5, 90, false)).toBeGreaterThan(0);
  expect(flow("tube", 0.5, 90, true)).toBe(0);
  expect(flow("tube", 0.5, 130, true)).toBeGreaterThan(0);
  expect(flow("tube", 0, 130, true)).toBe(0);
});

it("forms a centered mound that flattens near capacity without losing area", async () => {
  const { mound } = await import("./pouring");
  for (const fraction of [0.01, 0.3, 0.99]) {
    const { profile, level, slope } = mound("tube", fraction);
    expect(
      area(submerged(profile, level)) / area(outline("tube", 0)),
    ).toBeCloseTo(fraction, 4);
    expect(slope).toBeLessThanOrEqual(Math.tan((29 * Math.PI) / 180));
    expect(level).toBeGreaterThanOrEqual(0);
  }
});

it("settles after a sudden rotation", async () => {
  const { settle } = await import("./pouring");
  const s = { lean: 0, velocity: 0 };
  settle(s, 45, 1 / 60);
  expect(s.lean).toBeGreaterThan(1);
  for (let i = 0; i < 180; i++) settle(s, 0, 1 / 60);
  expect(Math.abs(s.lean)).toBeLessThan(0.01);
});
