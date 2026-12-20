from app.domain.matter import sync_extract_volume, volume_of
from app.domain.models import Experiment, InjectionContext, ProduceLot, ProduceMaterialState, SampleWeighing, WorkbenchTool
from app.services.helpers.produce_canonical import collect_produce_lots
from app.services.helpers.produce_material_states import find_material_state
from app.services.helpers.tool_liquids import ACETONITRILE_ID, ISTD_SOLUTION_ID
from app.services.physical_simulation_service import PhysicalSimulationService

ISTD_REFERENCE_CONC_NG_PER_ML = 100.0


def _effective_residues(
    produce_fractions: list,
    produce_lots: list[ProduceLot],
    material_states: list[ProduceMaterialState],
) -> dict[str, float]:
    """Return weighted-average effective residues (µg/kg) across all fractions in a tube.

    Effective = initial_residue x degradation_factor. Fractions from the same lot
    are combined proportionally by mass.
    """
    lot_map = {lot.id: lot for lot in produce_lots}
    # A wetted portion gets a material state of its own, distinct from the one
    # describing the stock it was scooped from, and both carry the same lot id.
    # Resolving by lot id alone returns whichever comes first -- usually the
    # untouched powder still in the jar -- so the exotherm's cost would show up
    # or not depending on where the two containers sat on the bench.
    states_by_id = {state.id: state for state in material_states}

    total_mass_g = 0.0
    weighted: dict[str, float] = {}
    for fraction in produce_fractions:
        mass = fraction.true_mass_g if fraction.true_mass_g is not None else fraction.mass_g
        total_mass_g += mass
        lot = lot_map.get(fraction.produce_lot_id)
        if not lot or not lot.pesticide_residues:
            continue
        state = states_by_id.get(fraction.produce_material_state_id) or find_material_state(material_states, lot.id)
        factors = state.pesticide_degradation_factors if state else {}
        for compound, initial in lot.pesticide_residues.items():
            factor = max(0.0, min(1.0, factors.get(compound, 1.0)))
            weighted[compound] = weighted.get(compound, 0.0) + initial * factor * mass
    return {key: value / total_mass_g for key, value in weighted.items()} if total_mass_g else {}


def _aliquot_homogeneity(
    produce_fractions: list,
    material_states: list[ProduceMaterialState],
) -> float | None:
    """Mass-weighted grind homogeneity of the powder weighed into the tube."""
    total_mass_g = 0.0
    weighted = 0.0
    states_by_id = {state.id: state for state in material_states}
    for fraction in produce_fractions:
        state = states_by_id.get(fraction.produce_material_state_id) or find_material_state(material_states, fraction.produce_lot_id)
        if state is None or state.homogeneity_score is None:
            continue
        mass = fraction.true_mass_g if fraction.true_mass_g is not None else fraction.mass_g
        total_mass_g += mass
        weighted += state.homogeneity_score * mass
    if total_mass_g <= 0:
        return None
    return weighted / total_mass_g


def build_extract_injection_context(
    experiment: Experiment,
    tube: WorkbenchTool,
    extract_volume_ml: float,
    *,
    sample_mass_g: float | None = None,
    sample_true_mass_g: float | None = None,
    extract_true_volume_ml: float | None = None,
    istd_volume_ml: float | None = None,
    istd_true_volume_ml: float | None = None,
) -> InjectionContext:
    # A weighed test portion is a fraction: the spatula moves powder into the
    # tube while the ProduceLot carrying the residue concentrations stays in the
    # jar it was scooped from. So the lot behind a fraction has to be looked up
    # experiment-wide — restricting the search to the tube or to bench surfaces
    # silently yields no residues, and the sample injects as a blank.
    all_lots: list[ProduceLot] = list(tube.produce_lots)
    known_lot_ids = {lot.id for lot in all_lots}
    experiment_lots = collect_produce_lots(experiment)
    for fraction in tube.produce_fractions:
        if fraction.produce_lot_id in known_lot_ids:
            continue
        lot = experiment_lots.get(fraction.produce_lot_id)
        if lot is not None:
            all_lots.append(lot)
            known_lot_ids.add(lot.id)

    total_sample_mass_g = sum(fraction.mass_g for fraction in tube.produce_fractions)
    total_sample_true_mass_g = sum(
        fraction.true_mass_g if fraction.true_mass_g is not None else fraction.mass_g for fraction in tube.produce_fractions
    )
    if total_sample_mass_g <= 0:
        raise ValueError(f"{tube.label} contains no sample mass to pipette.")
    acetonitrile = next((liquid for liquid in tube.liquids if liquid.liquid_id == ACETONITRILE_ID), None)
    total_extract_volume_ml = acetonitrile.volume_ml if acetonitrile is not None else 10.0
    total_extract_true_volume_ml = (
        acetonitrile.true_volume_ml if acetonitrile is not None and acetonitrile.true_volume_ml is not None else total_extract_volume_ml
    )
    if total_extract_volume_ml <= 0:
        raise ValueError(f"{tube.label} contains no extract volume to pipette.")
    volume_ratio = extract_volume_ml / total_extract_volume_ml
    true_volume_ratio = (
        extract_true_volume_ml / total_extract_true_volume_ml
        if extract_true_volume_ml is not None and total_extract_true_volume_ml > 0
        else volume_ratio
    )
    istd_liquid = next((liquid for liquid in tube.liquids if liquid.liquid_id == ISTD_SOLUTION_ID), None)
    effective = _effective_residues(tube.produce_fractions, all_lots, experiment.produce_material_states)

    # Drawn once per tube and memoised on its extraction result: two vials poured
    # from the same extract come from the same weighed aliquot, so they must
    # carry the same sampling bias.
    extraction_result = tube.quechers_extraction_result
    if extraction_result is not None and extraction_result.sampling_representativeness is None:
        extraction_result.sampling_representativeness = PhysicalSimulationService.draw_sampling_representativeness(
            _aliquot_homogeneity(tube.produce_fractions, experiment.produce_material_states)
        )

    # Grime carried in with the powder: measured container contacts, plus a
    # nominal credit for anything left on a dirty bench. The poured aliquot takes
    # its share like everything else in the tube.
    foreign_matter_mg = sum(
        fraction.impurity_mass_mg + (PhysicalSimulationService.contaminated_fraction_impurity_mg if fraction.is_contaminated else 0.0)
        for fraction in tube.produce_fractions
    )

    return InjectionContext(
        source_tube_id=tube.id,
        # Every fraction in one tube comes from one commodity: the lot behind the
        # first is the matrix this extract will meet in the source.
        produce_type=all_lots[0].produce_type if all_lots else "apple",
        sample_mass_g=round(
            sample_mass_g if sample_mass_g is not None else total_sample_mass_g * volume_ratio,
            4,
        ),
        sample_true_mass_g=round(
            sample_true_mass_g if sample_true_mass_g is not None else total_sample_true_mass_g * true_volume_ratio,
            6,
        ),
        extract_volume_ml=round(extract_volume_ml, 3),
        effective_residues_ug_per_kg={key: round(value, 4) for key, value in effective.items()},
        extraction_result=tube.quechers_extraction_result,
        istd_volume_ml=(
            round(istd_volume_ml, 4)
            if istd_volume_ml is not None
            else round(istd_liquid.volume_ml * volume_ratio, 4)
            if istd_liquid is not None
            else None
        ),
        istd_reference_conc_ng_per_ml=ISTD_REFERENCE_CONC_NG_PER_ML,
        # The tube's own figures, deliberately not scaled by ``volume_ratio``.
        weighing=SampleWeighing(sample_mass_g=total_sample_mass_g, extract_volume_ml=total_extract_volume_ml),
        foreign_matter_mass_mg=round(foreign_matter_mg * volume_ratio, 6),
        extract_true_volume_ml=round(
            extract_true_volume_ml if extract_true_volume_ml is not None else extract_volume_ml,
            6,
        ),
        istd_true_volume_ml=(
            round(istd_true_volume_ml, 6)
            if istd_true_volume_ml is not None
            else round((istd_liquid.true_volume_ml or istd_liquid.volume_ml) * volume_ratio, 6)
            if istd_liquid is not None
            else None
        ),
    )


def ensure_supernatant_context(experiment: Experiment, source: WorkbenchTool) -> None:
    """Snapshot dissolved material before the first withdrawal or spill."""
    if source.injection_context is not None or not source.produce_fractions or not source.quechers_extraction_result:
        return
    volume = volume_of(source.liquids)
    if volume.nominal <= 0 or not sum(f.mass_g for f in source.produce_fractions):
        return
    source.injection_context = build_extract_injection_context(
        experiment,
        source,
        volume.nominal,
        extract_true_volume_ml=volume.actual,
        sample_mass_g=sum(f.mass_g for f in source.produce_fractions),
        sample_true_mass_g=sum(f.true_mass_g or 0 for f in source.produce_fractions),
    )
    sync_extract_volume(source)
