import type { Experiment } from "@/types/experiment";
import type { BenchToolInstance, MaterialLoss } from "@/types/workbench";

const incidents: Record<MaterialLoss["cause"], [string, string]> = {
  spatula_discard: ["Discarded powder", "Poudre jetée"],
  pressure_pop: ["Cap released under pressure", "Bouchon éjecté"],
  pressure_vent: ["Opened under pressure", "Ouverture sous pression"],
  centrifuged_open: ["Uncapped centrifugation", "Centrifugation sans bouchon"],
  vortexed_open: ["Uncapped vortex mixing", "Vortex sans bouchon"],
};

function standardStatus(tool: BenchToolInstance, fr: boolean) {
  const extract = tool.injectionContext;
  const phase = extract?.extractionResult?.istdPhase ?? tool.quechersExtractionResult?.istdPhase;
  const present = tool.liquids.some((l) => l.liquidId === "istd_solution" && l.volume_ml > 0);
  if (!present) return fr ? "ISTD absent" : "No ISTD";
  if (tool.calibrationContext) return fr ? "Étalon avec ISTD" : "Standard with ISTD";
  if (extract?.hasLateIstd) return fr ? "ISTD ajouté après extraction" : "ISTD added after extraction";
  if (phase === "pre_solvent" || phase === "pre_salts")
    return fr ? "ISTD ajouté avant les sels" : "ISTD added before salts";
  if (extract || phase === "post_salts" || tool.istdPhaseAdded === "post_salts")
    return fr ? "ISTD tardif · rendement non corrigé" : "Late ISTD · recovery uncorrected";
  return fr ? "ISTD présent" : "ISTD present";
}

export function PreparationReport({ experiment, fr }: { experiment: Experiment; fr: boolean }) {
  const losses = experiment.materialLosses ?? [];
  const samples = [
    ...experiment.workbench.slots,
    ...experiment.workspace.widgets.filter((w) => w.isPresent),
    ...experiment.rack.slots,
  ].flatMap(({ tool, label }) =>
    tool && (tool.injectionContext || tool.calibrationContext || tool.quechersExtractionResult || tool.istdPhaseAdded)
      ? [{ tool, label }] : [],
  );
  if (!losses.length && !samples.length) return null;
  const format = new Intl.NumberFormat(fr ? "fr-FR" : "en-US", { maximumFractionDigits: 6 });
  const sum = (values: Record<string, number>) =>
    Object.values(values).reduce((total, value) => total + value, 0);
  return (
    <section className="prep-report" data-testid="prep-report">
      <h3>{fr ? "Bilan de préparation" : "Preparation report"}</h3>
      {losses.length > 0 && (
        <details open>
          <summary>{fr ? "Pertes de matière" : "Material losses"} · {losses.length}</summary>
          {losses.map((loss) => (
            <div className="prep-event" key={loss.id}>
              <span>{loss.cause === "spatula_discard" && fr ? "Spatule" : loss.sourceLabel} · {incidents[loss.cause][fr ? 1 : 0]}</span>
              <strong>{[
                sum(loss.solidG) ? format.format(sum(loss.solidG)) + " g" : "",
                sum(loss.liquidMl) ? format.format(sum(loss.liquidMl)) + " mL" : "",
              ].filter(Boolean).join(" + ")}</strong>
            </div>
          ))}
        </details>
      )}
      {samples.map(({ tool, label }) => (
        <div className="prep-event" key={tool.id}>
          <span>{label} · {tool.fieldLabelText || tool.label}</span>
          <b>{standardStatus(tool, fr)}</b>
        </div>
      ))}
      <p>{fr
        ? "Le rapport analyte/ISTD peut corriger un rendement commun aux deux composés. Il ne restitue ni la matière perdue ni les résidus dégradés avant l’ajout."
        : "The analyte/ISTD ratio can correct for shared recovery. It cannot restore lost material or residues degraded before spiking."}</p>
    </section>
  );
}
