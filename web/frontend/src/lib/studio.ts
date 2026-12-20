import { vesselContents } from "./vessel-contents";
import * as api from "./api";
import type { Experiment } from "@/types/experiment";
import type { Vessel } from "./glass";

export const kit: Vessel[] = [
  {
    kind: "tube",
    capacity: 50,
    liquid: 32,
    powder: 0,
    name: "Eau ultrapure",
    color: "#43e9ff",
  },
  {
    kind: "tube",
    capacity: 50,
    liquid: 0,
    powder: 0,
    name: "Tube conique",
    color: "#43e9ff",
  },
  {
    kind: "jar",
    capacity: 2000,
    liquid: 0,
    powder: 640,
    name: "Poudre de pomme",
    color: "#ffc179",
  },
  {
    kind: "vial",
    capacity: 2,
    liquid: 0,
    powder: 0,
    name: "Fiole LC-MS",
    color: "#43e9ff",
  },
  {
    kind: "tube",
    capacity: 50,
    liquid: 24,
    powder: 0,
    name: "Acétonitrile",
    color: "#a998ff",
  },
].map((item, i) => ({
  ...item,
  kind: item.kind as Vessel["kind"],
  sealed: false,
  id: String(i),
  slot: "station_" + (i + 1),
}));

export function vessels(exp: Experiment, en = false): Vessel[] {
  return exp.workbench.slots.flatMap(({ id, tool }) => {
    if (
      !tool ||
      !["storage_jar", "centrifuge_tube", "sample_vial"].includes(tool.toolType)
    )
      return [];
    const kind =
      tool.toolType === "storage_jar"
        ? "jar"
        : tool.toolType === "sample_vial"
          ? "vial"
          : "tube";
    const { suspended, pellet, liquid, powder, acn, color } = vesselContents(tool);
    const name = suspended ? "Suspension" : liquid
      ? tool.liquids.length > 1
        ? "Mélange"
        : acn
          ? "Acétonitrile"
          : tool.liquids[0].liquidId === "ultrapure_water_rinse"
            ? "Eau ultrapure"
            : tool.liquids[0].name
      : powder
        ? "Poudre de pomme"
        : kind === "jar"
          ? "Pot"
          : kind === "tube"
            ? "Tube conique"
            : "Fiole LC-MS";
    return [
      {
        id: tool.id,
        slot: id,
        kind,
        name:
          tool.fieldLabelText ||
          tool.labels?.find((l) => l.text.trim())?.text ||
          (suspended ? "Suspension" : en
            ? liquid
              ? tool.liquids.length > 1
                ? "Mixture"
                : tool.liquids[0].name
              : powder
                ? "Apple powder"
                : tool.label
            : name),
        capacity: tool.capacity_ml,
        liquid,
        powder,
        suspended,
        pellet,
        sealed: !!tool.isSealed,
        color,
      },
    ];
  });
}

export async function provision() {
  let exp = await api.createExperiment("Atelier de formulation");
  for (const item of kit) {
    if (!exp.workbench.slots.some((s) => s.id === item.slot))
      exp = await api.addWorkbenchSlot(exp.id);
    const id = {
      jar: "hdpe_storage_jar_2l",
      tube: "centrifuge_tube_50ml",
      vial: "sample_vial_lcms",
    }[item.kind];
    exp = await api.moveObject(exp.id, {
      entity: { kind: "tool", id },
      source: { kind: "palette", id },
      destination: { kind: "workbench_slot", id: item.slot },
    });
    if (item.powder)
      exp = await api.createDebugProduceLotOnWorkbench(exp.id, {
        preset_id: "apple_powder_residual_co2",
        target_slot_id: item.slot,
        total_mass_g: item.powder,
        residual_co2_mass_g: 0,
        temperature_c: -62,
      });
    if (item.liquid)
      exp = await api.addLiquidToWorkbenchTool(exp.id, {
        slot_id: item.slot,
        liquid_id:
          item.slot === "station_1"
            ? "ultrapure_water_rinse"
            : "acetonitrile_extraction",
        volume_ml: item.liquid,
      });
  }
  return exp;
}

export const supplies = {
  water: [
    "Eau ultrapure · 32 mL",
    "centrifuge_tube_50ml",
    "ultrapure_water_rinse",
    32,
  ],
  solvent: [
    "Acétonitrile · 24 mL",
    "centrifuge_tube_50ml",
    "acetonitrile_extraction",
    24,
  ],
  tube: ["Tube · 50 mL", "centrifuge_tube_50ml"],
  vial: ["Fiole · 2 mL", "sample_vial_lcms"],
  jar: ["Pot · 2 L", "hdpe_storage_jar_2l"],
} as const;

export async function addSupply(
  current: Experiment,
  key: keyof typeof supplies,
  update: (next: Experiment) => void,
  targetSlot?: string,
) {
  const [, id, liquid_id, volume_ml] = supplies[key];
  const empty = (e: Experiment) =>
    e.workbench.slots.find((s) => (!targetSlot || targetSlot === s.id) && !s.tool && !s.surfaceProduceLots?.length);
  let slot = empty(current);
  if (!slot && !targetSlot) {
    current = await api.addWorkbenchSlot(current.id);
    update(current);
    slot = empty(current);
  }
  if (!slot) throw new Error("Aucun emplacement libre.");
  const placed = await api.moveObject(current.id, {
    entity: { kind: "tool", id },
    source: { kind: "palette", id },
    destination: { kind: "workbench_slot", id: slot.id },
  });
  update(placed);
  const next = liquid_id
    ? await api.addLiquidToWorkbenchTool(current.id, {
        slot_id: slot.id,
        liquid_id,
        volume_ml,
      })
    : placed;
  return { next, slot: slot.id };
}
