from __future__ import annotations

from copy import deepcopy
from typing import cast

from app.domain.matter import ISTD_SOLUTION_ID, Volume, allocate, combine_stocks, shrink_injection_context, volume_of, weighted_mean
from app.domain.models import (
    Experiment,
    InjectionContext,
    ProduceFraction,
    ProduceFractionLocationKind,
    ProduceLot,
    TransferPortion,
    WorkbenchLiquid,
    WorkbenchTool,
)
from app.domain.rules import can_tool_accept_liquids
from app.services.helpers.extract import build_extract_injection_context, ensure_supernatant_context
from app.services.helpers.produce_canonical import (
    _pour_produce_fractions_proportional,
    _split_produce_fraction,
    collect_produce_lots,
    get_tool_remaining_fill_capacity_ml,
)
from app.services.helpers.tool_liquids import (
    CALIBRATION_SOLUTION_ID,
    on_liquid_received,
    raise_if_quechers_unusable,
    transfer_liquid_portion,
)
from app.services.physical_simulation_service import PhysicalSimulationService


def _scaled_injection_context(
    context: InjectionContext,
    ratio: float,
    extract_volume_ml: float,
    *,
    true_ratio: float | None = None,
    extract_true_volume_ml: float | None = None,
    sample_mass_g: float | None = None,
    sample_true_mass_g: float | None = None,
) -> InjectionContext:
    actual_true_ratio = ratio if true_ratio is None else true_ratio
    context_true_sample_mass_g = context.sample_true_mass_g if context.sample_true_mass_g is not None else context.sample_mass_g
    context_true_extract_volume_ml = context.extract_true_volume_ml if context.extract_true_volume_ml is not None else context.extract_volume_ml
    return InjectionContext(
        source_tube_id=context.source_tube_id,
        # Rides along untouched: an aliquot does not re-weigh the test portion.
        weighing=context.weighing,
        late_istd_fraction=context.late_istd_fraction,
        foreign_matter_mass_mg=context.foreign_matter_mass_mg * actual_true_ratio,
        sample_mass_g=round(
            sample_mass_g if sample_mass_g is not None else context.sample_mass_g * ratio,
            4,
        ),
        sample_true_mass_g=round(
            sample_true_mass_g if sample_true_mass_g is not None else context_true_sample_mass_g * actual_true_ratio,
            6,
        ),
        extract_volume_ml=round(extract_volume_ml, 3),
        effective_residues_ug_per_kg=dict(context.effective_residues_ug_per_kg),
        # Splitting an extract does not change what it was extracted from.
        produce_type=context.produce_type,
        extraction_result=context.extraction_result,
        istd_volume_ml=round(context.istd_volume_ml * ratio, 4) if context.istd_volume_ml else None,
        istd_reference_conc_ng_per_ml=context.istd_reference_conc_ng_per_ml,
        extract_true_volume_ml=round(
            extract_true_volume_ml if extract_true_volume_ml is not None else context_true_extract_volume_ml * actual_true_ratio,
            6,
        ),
        istd_true_volume_ml=(round(context.istd_true_volume_ml * actual_true_ratio, 6) if context.istd_true_volume_ml else None),
    )


def _merge_injection_context(base: InjectionContext, addition: InjectionContext) -> None:
    """Add ``addition``'s extract to ``base``, which always comes from one tube.

    Both the portion and the vial refuse contents from a second tube, so the two
    contexts describe the same test portion and ``base.weighing`` still holds.
    """
    base_true_sample_mass_g = base.sample_true_mass_g if base.sample_true_mass_g is not None else base.sample_mass_g
    addition_true_sample_mass_g = addition.sample_true_mass_g if addition.sample_true_mass_g is not None else addition.sample_mass_g
    base_true_extract_volume_ml = base.extract_true_volume_ml if base.extract_true_volume_ml is not None else base.extract_volume_ml
    addition_true_extract_volume_ml = addition.extract_true_volume_ml if addition.extract_true_volume_ml is not None else addition.extract_volume_ml
    base.foreign_matter_mass_mg += addition.foreign_matter_mass_mg
    base.sample_mass_g = round(base.sample_mass_g + addition.sample_mass_g, 4)
    base.sample_true_mass_g = round(
        base_true_sample_mass_g + addition_true_sample_mass_g,
        6,
    )
    base.extract_volume_ml = round(base.extract_volume_ml + addition.extract_volume_ml, 3)
    base.extract_true_volume_ml = round(
        base_true_extract_volume_ml + addition_true_extract_volume_ml,
        6,
    )
    base.late_istd_fraction = weighted_mean(
        base.late_istd_fraction, base.istd_true_volume_ml or 0, addition.late_istd_fraction, addition.istd_true_volume_ml or 0
    )
    if addition.istd_volume_ml:
        base.istd_volume_ml = round((base.istd_volume_ml or 0) + addition.istd_volume_ml, 4)
    if addition.istd_true_volume_ml:
        base.istd_true_volume_ml = round(
            (base.istd_true_volume_ml or 0.0) + addition.istd_true_volume_ml,
            6,
        )


def _refresh_portion(portion: TransferPortion) -> None:
    liquid = volume_of(portion.liquids)
    portion.volume_ml = round(liquid.nominal + sum(f.mass_g for f in portion.produce_fractions), 6)
    portion.true_volume_ml = round(liquid.actual + sum(f.true_mass_g or 0 for f in portion.produce_fractions), 6)


def _sync_produce_lot_masses(
    produce_lots: list[ProduceLot],
    produce_fractions: list[ProduceFraction],
) -> None:
    masses_by_lot_id: dict[str, float] = {}
    for fraction in produce_fractions:
        masses_by_lot_id[fraction.produce_lot_id] = masses_by_lot_id.get(fraction.produce_lot_id, 0.0) + max(fraction.mass_g, 0.0)
    for lot in produce_lots:
        lot.total_mass_g = round(masses_by_lot_id.get(lot.id, 0.0), 3)
    true_mass_lot_ids = {fraction.produce_lot_id for fraction in produce_fractions if (fraction.true_mass_g or 0.0) > 0}
    produce_lots[:] = [lot for lot in produce_lots if lot.total_mass_g > 0 or lot.id in true_mass_lot_ids]


def _copy_missing_produce_lots(
    source_lots: list[ProduceLot],
    target_lots: list[ProduceLot],
    fractions: list[ProduceFraction],
) -> None:
    target_ids = {lot.id for lot in target_lots}
    required_ids = {fraction.produce_lot_id for fraction in fractions}
    for lot in source_lots:
        if lot.id in required_ids and lot.id not in target_ids:
            target_lots.append(deepcopy(lot))
            target_ids.add(lot.id)


def _find_tool_produce_location(
    experiment: Experiment,
    tool_id: str,
) -> tuple[ProduceFractionLocationKind, str]:
    for tool in experiment.basket_tools:
        if tool.id == tool_id:
            return "basket_tool", tool.id
    for slot in experiment.workbench.slots:
        if slot.tool is not None and slot.tool.id == tool_id:
            return "workbench_tool", slot.id
    for slot in experiment.rack.slots:
        if slot.tool is not None and slot.tool.id == tool_id:
            return "rack_tool", slot.id
    for widget in experiment.workspace.widgets:
        if widget.tool is not None and widget.tool.id == tool_id:
            return "workspace_widget_tool", widget.id
    raise ValueError("Pipette target location not found.")


def withdraw(experiment: Experiment, source: WorkbenchTool, portion: TransferPortion, amount_ml: float, *, metered: bool) -> float:
    raise_if_quechers_unusable(source)
    # After centrifugation a QuEChERS extract stratifies: the matrix solids
    # settle into a pellet and only the acetonitrile supernatant is drawn,
    # leaving the pellet behind. Before separation the tube is still a turbid
    # suspension, pipetted "as-is" — the solvent carries matrix solids along.
    supernatant_only = (
        source.tool_type == "centrifuge_tube" and source.quechers_state.phase == "separated" and source.quechers_extraction_result is not None
    )
    # A spatula can leave the lot record in the original jar. Phase follows the
    # fraction even if the original lot is elsewhere in the experiment.
    phases = {state.id: state.material_state for state in experiment.produce_material_states}
    local_lots = {lot.id for lot in source.produce_lots}
    pipettable_fractions = (
        []
        if supernatant_only
        else [
            f
            for f in source.produce_fractions
            if phases.get(f.produce_material_state_id) == "slurry" or (f.produce_material_state_id not in phases and f.produce_lot_id in local_lots)
        ]
    )
    components = [
        (
            "liquid",
            liquid,
            liquid.volume_ml,
            liquid.true_volume_ml if liquid.true_volume_ml is not None else liquid.volume_ml,
        )
        for liquid in source.liquids
        if liquid.volume_ml > 0
    ] + [
        (
            "produce",
            fraction,
            fraction.mass_g,
            fraction.true_mass_g if fraction.true_mass_g is not None else fraction.mass_g,
        )
        for fraction in pipettable_fractions
        if fraction.mass_g > 0
    ]
    nominal_available = [nominal_amount for _, _, nominal_amount, _ in components]
    true_available = [max(true_amount, 0.0) for _, _, _, true_amount in components]
    total_source_ml = round(sum(nominal_available), 6)
    if total_source_ml <= 0:
        raise ValueError(f"{source.label} contains no liquid or material to aspirate.")
    if portion.source_tool_id not in (None, source.id):
        raise ValueError("The pipette contains another liquid; dispense it first.")
    requested_ml = min(amount_ml, portion.capacity_ml - portion.volume_ml, total_source_ml)
    if requested_ml <= 0:
        return 0.0
    nominal_allocations = allocate(requested_ml, nominal_available)
    if requested_ml >= total_source_ml:
        true_allocations = true_available
    elif metered:
        weights = PhysicalSimulationService.draw_aspiration_weights(true_available, source.contents_homogeneity)
        true_allocations = allocate(PhysicalSimulationService.draw_dispensed_volume(requested_ml), true_available, weights)
    else:
        # A player-controlled pour moves a fraction of each constituent, without
        # introducing a second dispensing error after the initial preparation.
        true_allocations = allocate(sum(true_available) * requested_ml / total_source_ml, true_available)
    for i, moved in enumerate(nominal_allocations):
        if not moved:
            true_allocations[i] = 0.0
        elif moved == nominal_available[i]:
            true_allocations[i] = true_available[i]
    requested_true_ml = round(sum(true_allocations), 6)
    if sum(nominal_allocations) <= 0:
        return 0.0

    nominal_sample_mass_g = true_sample_mass_g = nominal_istd_volume_ml = true_istd_volume_ml = 0.0
    for (_, component, _, _), nominal, actual in zip(components, nominal_allocations, true_allocations, strict=True):
        if isinstance(component, ProduceFraction):
            nominal_sample_mass_g += nominal
            true_sample_mass_g += actual
        elif component.liquid_id == ISTD_SOLUTION_ID:
            nominal_istd_volume_ml += nominal
            true_istd_volume_ml += actual
    aspirated_context = _build_aspirated_context(
        experiment,
        source,
        portion,
        requested_ml,
        requested_true_ml,
        total_source_ml,
        round(sum(true_available), 6),
        nominal_sample_mass_g,
        true_sample_mass_g,
        nominal_istd_volume_ml,
        true_istd_volume_ml,
    )
    source_lots_before = list(source.produce_lots)
    if pipettable_fractions:
        _copy_missing_produce_lots(list(collect_produce_lots(experiment).values()), source_lots_before, pipettable_fractions)
    for (kind, component), nominal_amount, true_amount in zip(
        (component[:2] for component in components),
        nominal_allocations,
        true_allocations,
        strict=True,
    ):
        if kind == "liquid":
            liquid = cast(WorkbenchLiquid, component)
            transfer_liquid_portion(
                source.liquids,
                portion.liquids,
                liquid,
                nominal_amount,
                target_id_prefix="pipette_liquid",
                true_volume_ml=true_amount,
            )
            continue
        fraction = cast(ProduceFraction, component)
        transferred = _split_produce_fraction(
            fraction,
            nominal_amount / fraction.mass_g,
            true_ratio=(true_amount / (fraction.true_mass_g or 0.0) if (fraction.true_mass_g or 0.0) > 0 else 0.0),
            location_kind="pipette",
            location_id="pipette",
            container_id="pipette",
            container_label="Pipette",
        )
        if transferred is not None:
            portion.produce_fractions.append(transferred)
    source.liquids = [liquid for liquid in source.liquids if liquid.volume_ml > 0 or (liquid.true_volume_ml or 0.0) > 0]
    source.produce_fractions = [fraction for fraction in source.produce_fractions if fraction.mass_g > 0 or (fraction.true_mass_g or 0.0) > 0]
    _copy_missing_produce_lots(source_lots_before, portion.produce_lots, portion.produce_fractions)
    _sync_produce_lot_masses(source.produce_lots, source.produce_fractions)
    _sync_produce_lot_masses(portion.produce_lots, portion.produce_fractions)
    _refresh_portion(portion)
    portion.source_tool_id = source.id
    portion.injection_context = aspirated_context
    # The calibration identity rides along with the calibration solution: once the
    # portion holds any of the standard, it carries the source's fixed level so the
    # vial it is later dispensed into is recognised as a calibration point.
    if source.calibration_context is not None and any(liquid.liquid_id == CALIBRATION_SOLUTION_ID for liquid in portion.liquids):
        portion.calibration_context = deepcopy(source.calibration_context)
    if not source.liquids and not source.produce_fractions:
        source.injection_context = None
    if not any(item.liquid_id == ISTD_SOLUTION_ID for item in source.liquids):
        source.istd_phase_added = None
    if not any(item.liquid_id == CALIBRATION_SOLUTION_ID for item in source.liquids):
        source.calibration_context = None
    return requested_ml


def _build_aspirated_context(
    experiment: Experiment,
    source: WorkbenchTool,
    portion: TransferPortion,
    nominal_ml: float,
    true_ml: float,
    total_source_ml: float,
    total_source_true_ml: float,
    nominal_sample_mass_g: float,
    true_sample_mass_g: float,
    nominal_istd_volume_ml: float,
    true_istd_volume_ml: float,
) -> InjectionContext | None:
    if source.quechers_extraction_result is not None and source.produce_fractions and source.quechers_state.phase == "separated":
        # Once separation is complete, the pellet stays put. Only the dissolved
        # analyte remaining in the supernatant is available for the next draw.
        ensure_supernatant_context(experiment, source)
    elif source.quechers_extraction_result is not None and source.produce_fractions:
        existing_nominal_sample_mass_g = sum(fraction.mass_g for fraction in portion.produce_fractions)
        existing_true_sample_mass_g = sum(
            fraction.true_mass_g if fraction.true_mass_g is not None else fraction.mass_g for fraction in portion.produce_fractions
        )
        existing_istd = next(
            (liquid for liquid in portion.liquids if liquid.liquid_id == "istd_solution"),
            None,
        )
        total_nominal_istd_volume_ml = (existing_istd.volume_ml if existing_istd is not None else 0.0) + nominal_istd_volume_ml
        total_true_istd_volume_ml = (
            existing_istd.true_volume_ml if existing_istd is not None and existing_istd.true_volume_ml is not None else 0.0
        ) + true_istd_volume_ml
        return build_extract_injection_context(
            experiment,
            source,
            portion.volume_ml + nominal_ml,
            sample_mass_g=(
                existing_nominal_sample_mass_g + nominal_sample_mass_g if existing_nominal_sample_mass_g + nominal_sample_mass_g > 0 else None
            ),
            sample_true_mass_g=(existing_true_sample_mass_g + true_sample_mass_g if existing_true_sample_mass_g + true_sample_mass_g > 0 else None),
            extract_true_volume_ml=(portion.true_volume_ml or 0.0) + true_ml,
            istd_volume_ml=(total_nominal_istd_volume_ml if total_nominal_istd_volume_ml > 0 else None),
            istd_true_volume_ml=(total_true_istd_volume_ml if total_true_istd_volume_ml > 0 else None),
        )
    if source.injection_context is None:
        return portion.injection_context
    # The source carries extract that was dispensed into it earlier: the
    # aspirated share takes a proportional part of that provenance along.
    share_ratio = min(nominal_ml / total_source_ml, 1.0)
    true_share_ratio = (
        min(
            true_ml / total_source_true_ml,
            1.0,
        )
        if total_source_true_ml > 0
        else share_ratio
    )
    source_context = source.injection_context
    original_sample_mass_g = source_context.sample_mass_g
    original_true_sample_mass_g = source_context.sample_true_mass_g if source_context.sample_true_mass_g is not None else source_context.sample_mass_g
    share = _scaled_injection_context(
        source_context,
        share_ratio,
        nominal_ml,
        true_ratio=true_share_ratio,
        extract_true_volume_ml=true_ml,
        sample_mass_g=(nominal_sample_mass_g if nominal_sample_mass_g > 0 else None),
        sample_true_mass_g=(true_sample_mass_g if true_sample_mass_g > 0 else None),
    )
    remaining_ratio = 1.0 - share_ratio
    true_remaining_ratio = 1.0 - true_share_ratio
    if remaining_ratio <= 0 and source.quechers_state.phase != "separated":
        source.injection_context = None
    else:
        shrink_injection_context(
            source_context,
            remaining_ratio,
            max(total_source_ml - nominal_ml, 0.0),
            true_remaining_ratio=true_remaining_ratio,
            extract_true_volume_ml=max(total_source_true_ml - true_ml, 0.0),
        )
        if nominal_sample_mass_g > 0:
            source_context.sample_mass_g = round(
                max(original_sample_mass_g - nominal_sample_mass_g, 0.0),
                4,
            )
        if true_sample_mass_g > 0:
            source_context.sample_true_mass_g = round(
                max(original_true_sample_mass_g - true_sample_mass_g, 0.0),
                6,
            )
    if portion.injection_context is not None:
        _merge_injection_context(share, portion.injection_context)
    return share


def deliver(experiment: Experiment, target: WorkbenchTool, portion: TransferPortion, amount_ml: float) -> float:
    raise_if_quechers_unusable(target)
    if not can_tool_accept_liquids(target.tool_type):
        raise ValueError(f"{target.label} does not accept liquids.")
    if target.is_sealed:
        raise ValueError(f"Open {target.label} before dispensing.")
    if not (portion.liquids or portion.produce_fractions) or portion.volume_ml <= 0:
        raise ValueError("The pipette is empty; aspirate some contents first.")
    pipette_context = portion.injection_context
    if (
        pipette_context is not None
        and target.injection_context is not None
        and target.injection_context.source_tube_id != pipette_context.source_tube_id
    ):
        raise ValueError("This vial already contains extract from another tube.")
    target_remaining_ml = get_tool_remaining_fill_capacity_ml(target, material_states=experiment.produce_material_states)
    requested_ml = min(amount_ml, portion.volume_ml, target_remaining_ml)
    if requested_ml <= 0:
        raise ValueError(f"{target.label} is already full.")

    if (portion.calibration_context and target.injection_context) or (pipette_context and target.calibration_context):
        raise ValueError("Impossible de mélanger un étalon et un extrait.")
    stock = volume_of(target.liquids, CALIBRATION_SOLUTION_ID)
    prior_istd = volume_of(target.liquids, ISTD_SOLUTION_ID).actual
    had_extract = target.injection_context is not None
    incoming = portion.calibration_context
    if incoming and target.calibration_context and set(incoming.compound_ids) != set(target.calibration_context.compound_ids):
        raise ValueError("Étalons incompatibles.")
    target_had_contents = bool(target.liquids or target.produce_fractions)
    volume_before_ml = portion.volume_ml
    ratio = requested_ml / volume_before_ml
    dispensed_ml = 0.0
    liquid_amounts = allocate(requested_ml, [lq.volume_ml for lq in portion.liquids] + [sum(f.mass_g for f in portion.produce_fractions)])
    for liquid, amount in zip(list(portion.liquids), liquid_amounts[:-1], strict=True):
        dispensed_ml += transfer_liquid_portion(portion.liquids, target.liquids, liquid, amount, target_id_prefix="bench_liquid")
    produce_mass_before_g = sum(fraction.mass_g for fraction in portion.produce_fractions)
    if portion.produce_fractions:
        target_location_kind, target_location_id = _find_tool_produce_location(experiment, target.id)
        _copy_missing_produce_lots(
            portion.produce_lots,
            target.produce_lots,
            portion.produce_fractions,
        )
        _pour_produce_fractions_proportional(
            portion.produce_fractions,
            target.produce_fractions,
            liquid_amounts[-1] / produce_mass_before_g,
            target,
            location_kind=target_location_kind,
            location_id=target_location_id,
        )
        portion.produce_fractions = [fraction for fraction in portion.produce_fractions if fraction.mass_g > 0]
        produce_mass_after_g = sum(fraction.mass_g for fraction in portion.produce_fractions)
        dispensed_ml += produce_mass_before_g - produce_mass_after_g
        _sync_produce_lot_masses(target.produce_lots, target.produce_fractions)
        _sync_produce_lot_masses(portion.produce_lots, portion.produce_fractions)
    dispensed_ml = round(dispensed_ml, 6)
    if dispensed_ml <= 0:
        return 0.0

    if pipette_context is not None:
        addition = _scaled_injection_context(pipette_context, ratio, dispensed_ml)
        if target.injection_context is None:
            target.injection_context = addition
        else:
            _merge_injection_context(target.injection_context, addition)

    if incoming:
        final = volume_of(target.liquids, CALIBRATION_SOLUTION_ID)
        added = Volume(final.nominal - stock.nominal, final.actual - stock.actual)
        if added.nominal > 0:
            target.calibration_context = combine_stocks(target.calibration_context, stock, incoming, added)

    remaining_ratio = max(volume_before_ml - dispensed_ml, 0.0) / volume_before_ml
    _refresh_portion(portion)
    if portion.volume_ml <= 0 or not (portion.liquids or portion.produce_fractions):
        portion.volume_ml = 0.0
        portion.true_volume_ml = 0.0
        portion.liquids = []
        portion.produce_lots = []
        portion.produce_fractions = []
        portion.source_tool_id = None
        portion.injection_context = None
    elif pipette_context is not None:
        shrink_injection_context(pipette_context, remaining_ratio, portion.volume_ml)
    # Once no standard remains in the portion, drop the calibration identity too.
    if not any(liquid.liquid_id == CALIBRATION_SOLUTION_ID for liquid in portion.liquids):
        portion.calibration_context = None
    target.contents_homogeneity = 0.0 if target_had_contents else 1.0
    # Solvent and ISTD can arrive before or after an aliquot in the same vial.
    late_ml = 0.0
    if pipette_context is None:
        late_ml = volume_of(target.liquids, ISTD_SOLUTION_ID).actual - prior_istd
    elif not had_extract:
        late_ml = prior_istd
    on_liquid_received(experiment, target, added_standard_ml=late_ml)
    return dispensed_ml
