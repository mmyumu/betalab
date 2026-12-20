import type { BenchToolInstance } from "@/types/workbench";

// Presentation units shared by the bench, pouring view and equipment cutaways.
export function vesselContents(tool: BenchToolInstance) {
  const matrix = (tool.produceFractions ?? []).reduce(
    (sum, f) => sum + (f.materialState === "slurry" ? f.massG : 0), 0);
  const pellet = tool.quechersState?.phase === "separated" ? matrix : 0;
  const suspended = matrix - pellet;
  const liquid = suspended + tool.liquids.reduce((sum, l) => sum + l.volume_ml, 0);
  const powder = tool.powderMassG ?? 0;
  const acn = tool.liquids[0]?.liquidId === "acetonitrile_extraction";
  const color = suspended ? "#e5aa66" : acn ? "#a998ff" : powder ? "#ffc179" : "#43e9ff";
  return { suspended, pellet, liquid, powder, acn, color };
}
