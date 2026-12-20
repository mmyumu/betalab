import type { Experiment } from "@/types/experiment";

// Read the current snapshot each time. Taking an instrument off the bench,
// reopening an experiment or undoing a step must also update the instruction.
export function labObjectives(e: Experiment, fr: boolean) {
  const say = (en: string, french: string) => (fr ? french : en);
  const widgets = e.workspace.widgets.filter((w) => w.isPresent);
  const has = (id: string) => widgets.some((w) => w.id === id);
  const reception = e.limsReception;
  const intake = () => {
    if (reception.status === "received")
      return say(
        "Label applied. Move the bag to the bench for preparation.",
        "Sac étiqueté. Déposez-le sur la paillasse pour la préparation.",
      );
    if (reception.printedLabelTicket)
      return say(
        "Drag the printed ticket onto the sample bag.",
        "Glissez le ticket imprimé sur le sac.",
      );
    if (reception.labSampleCode)
      return say(
        "Print the sample label at the LIMS terminal.",
        "Imprimez l’étiquette au terminal LIMS.",
      );
    if (reception.measuredGrossMassG != null)
      return say(
        "Weight captured. Enter the bag details in the reception record.",
        "Poids relevé. Recopiez les indications du sac dans le dossier de réception.",
      );
    if (!has("gross_balance"))
      return say(
        "Add the gross balance to weigh the incoming bag.",
        "Ajoutez la balance de réception pour peser le sac.",
      );
    return say(
      "Open the basket and drag the sample bag onto the balance.",
      "Ouvrez le panier et glissez le sac sur la balance.",
    );
  };
  const prep = () => {
    const grinder = widgets.find((w) => w.id === "grinder");
    if (grinder?.grinderFault)
      return say("Check the fault on the grinder display.", "Consultez le défaut affiché sur le broyeur.");
    if (grinder?.grinderRunRemainingMs)
      return say(
        "Grinding in progress. Prepare a jar for the powder.",
        "Broyage en cours. Préparez un pot pour la poudre.",
      );
    const materials = e.produceMaterialStates ?? [];
    if (materials.some((m) => m.materialState === "ground"))
      return say(
        "Weigh a portion of powder into a tube on the analytical balance.",
        "Pesez une portion de poudre dans un tube sur la balance analytique.",
      );
    if (materials.some((m) => m.materialState === "cut"))
      return say(
        "Transfer the pieces to the grinder and check the temperature.",
        "Transférez les morceaux au broyeur et surveillez la température.",
      );
    return say(
      "Open the sample bag and use the knife to cut the fruit.",
      "Ouvrez le sac et découpez les fruits avec le couteau.",
    );
  };
  const extraction = () => {
    const phases = [...e.workbench.slots, ...widgets].flatMap((w) =>
      w.tool?.quechersState ? [w.tool.quechersState.phase] : [],
    );
    if (phases.includes("separated"))
      return say(
        "Use the pipette to collect the separated extract in a vial.",
        "Prélevez l’extrait séparé à la pipette et déposez-le dans une fiole.",
      );
    if (phases.includes("separating"))
      return say(
        "Separation in progress. Prepare an open vial.",
        "Séparation en cours. Préparez une fiole ouverte.",
      );
    if (phases.includes("mixed"))
      return say(
        "Place the mixed tube in the centrifuge.",
        "Placez le tube mélangé dans la centrifugeuse.",
      );
    if (phases.includes("cemented") || phases.includes("contaminated"))
      return say(
        "Check the tube for a preparation fault.",
        "Contrôlez le défaut de préparation signalé sur le tube.",
      );
    if (phases.includes("reacting") || phases.includes("mixing"))
      return say(
        "Monitor the mixture on the vortex mixer.",
        "Surveillez le mélange sur le vortex.",
      );
    return say(
      "Prepare the extraction tube and monitor its temperature.",
      "Préparez le tube d’extraction et surveillez sa température.",
    );
  };
  const analysis = () => {
    if (e.rack.state === "completed")
      return say(
        "Acquisition complete. Inspect the chromatograms in Results.",
        "Acquisition terminée. Consultez les chromatogrammes dans Résultats.",
      );
    if (e.rack.state === "locked")
      return say(
        "Acquisition in progress. Follow the injections in Results.",
        "Acquisition en cours. Suivez les injections dans Résultats.",
      );
    if (e.rack.state === "loaded")
      return say(
        "Open the instrument console to configure the sequence.",
        "Ouvrez la console de l’instrument pour régler la séquence.",
      );
    if (!e.rack.slots.some((s) => s.tool))
      return say(
        "Place the prepared vials in the rack.",
        "Placez les fioles préparées dans le rack.",
      );
    if (e.rack.slots.some((s) => s.tool && !s.tool.isSealed))
      return say(
        "Seal the open vials in the rack.",
        "Fermez les fioles ouvertes dans le rack.",
      );
    return say(
      "Load the rack into the instrument.",
      "Chargez le rack dans l’instrument.",
    );
  };
  return [intake, prep, extraction, analysis];
}
