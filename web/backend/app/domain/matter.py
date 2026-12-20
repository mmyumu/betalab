"""Conservative splits, stock solutions and volume balances, independent of the UI."""

from collections.abc import Iterable
from dataclasses import dataclass

from app.domain.models import CalibrationContext, InjectionContext, LossCause, MaterialLoss, ProduceMaterialState, WorkbenchLiquid, WorkbenchTool

CALIBRATION_SOLUTION_ID = "calibration_solution"
ISTD_SOLUTION_ID = "istd_solution"


@dataclass(frozen=True, slots=True)
class Volume:
    nominal: float
    actual: float


def volume_of(liquids: Iterable[WorkbenchLiquid], substance: str | None = None) -> Volume:
    nominal = actual = 0.0
    for liquid in liquids:
        if substance is None or liquid.liquid_id == substance:
            nominal += liquid.volume_ml
            actual += liquid.true_volume_ml if liquid.true_volume_ml is not None else liquid.volume_ml
    return Volume(round(nominal, 6), round(actual, 6))


def sync_extract_volume(tool: WorkbenchTool, *, added_standard_ml: float = 0.0) -> None:
    """An extract carries a fixed mass of analyte in the entire suspension."""
    ctx = tool.injection_context
    if ctx is None:
        return
    volume = volume_of(tool.liquids)
    # The simulation treats suspended matrix as 1 g/mL. A pellet stays behind.
    suspended = [] if tool.quechers_state.phase == "separated" else tool.produce_fractions
    ctx.extract_volume_ml = round(volume.nominal + sum(f.mass_g for f in suspended), 6)
    ctx.extract_true_volume_ml = round(volume.actual + sum(f.true_mass_g if f.true_mass_g is not None else f.mass_g for f in suspended), 6)
    istd = volume_of(tool.liquids, ISTD_SOLUTION_ID)
    if added_standard_ml > 0 and istd.actual:
        # A fresh spike in a finished extract bypasses the extraction step.
        late = min(added_standard_ml, istd.actual)
        ctx.late_istd_fraction = weighted_mean(ctx.late_istd_fraction, istd.actual - late, 1.0, late)
    if not istd.nominal:
        ctx.late_istd_fraction = 0.0
    ctx.istd_volume_ml = istd.nominal or None
    ctx.istd_true_volume_ml = istd.actual if istd.nominal else None


def weighted_mean(first: float, old: float, second: float, added: float) -> float:
    return (first * old + second * added) / (old + added) if old + added else first


def combine_stocks(base: CalibrationContext | None, old: Volume, incoming: CalibrationContext, added: Volume) -> CalibrationContext:
    if base is None or old.nominal == 0:
        return CalibrationContext(incoming.level_ng_per_ml, list(incoming.compound_ids), incoming.true_level_ng_per_ml)
    if set(base.compound_ids) != set(incoming.compound_ids):
        raise ValueError("Étalons incompatibles.")
    return CalibrationContext(
        weighted_mean(base.level_ng_per_ml, old.nominal, incoming.level_ng_per_ml, added.nominal),
        list(base.compound_ids),
        weighted_mean(base.true_level_ng_per_ml or 0, old.actual, incoming.true_level_ng_per_ml or 0, added.actual),
    )


def allocate(total: float, available: list[float], weights: list[float] | None = None, *, precision: int = 6) -> list[float]:
    """Bounded proportional allocation. Assign leftover units by largest remainder."""
    scale = 10**precision
    limits = [max(0, round(value * scale)) for value in available]
    remaining = min(max(0, round(total * scale)), sum(limits))
    amounts = [0] * len(limits)
    active = [i for i, limit in enumerate(limits) if limit]
    while remaining and active:
        shares = {i: max(weights[i], 0) if weights is not None else limits[i] for i in active}
        if not sum(shares.values()):
            shares = {i: limits[i] for i in active}
        denominator = sum(shares.values())
        quotas = {i: remaining * shares[i] / denominator for i in active}
        capped = [i for i in active if quotas[i] >= limits[i]]
        if capped:
            for i in capped:
                amounts[i] = limits[i]
                remaining -= limits[i]
                active.remove(i)
            continue
        for i in active:
            amounts[i] = int(quotas[i])
            remaining -= amounts[i]
        for i in sorted(active, key=lambda i: quotas[i] - amounts[i], reverse=True)[:remaining]:
            amounts[i] += 1
        break
    return [amount / scale for amount in amounts]


GROUND_POWDER_APPARENT_DENSITY_G_PER_ML = 0.5
_DENSITY_G_PER_ML = {"ground": GROUND_POWDER_APPARENT_DENSITY_G_PER_ML, "slurry": 1.0, "cut": 0.72, "whole": 0.85}


def occupied_volume(tool: WorkbenchTool, states: list[ProduceMaterialState], *, excluded_liquid_id: str | None = None) -> Volume:
    """Nominal fill for gestures and actual displacement for the simulation clock."""
    liquid = volume_of(item for item in tool.liquids if item.id != excluded_liquid_id)
    nominal, actual = liquid.nominal, liquid.actual
    by_id = {s.id: s.material_state for s in states}
    by_lot = {s.produce_lot_id: s.material_state for s in states}
    represented = set()
    for f in tool.produce_fractions:
        represented.add(f.produce_lot_id)
        state = by_id.get(f.produce_material_state_id, by_lot.get(f.produce_lot_id, "whole"))
        density = _DENSITY_G_PER_ML.get(state, 0.85)
        nominal += f.mass_g / density
        actual += (f.true_mass_g if f.true_mass_g is not None else f.mass_g) / density
    for lot in tool.produce_lots:
        if lot.id not in represented:
            volume = lot.total_mass_g / _DENSITY_G_PER_ML.get(by_lot.get(lot.id, "whole"), 0.85)
            nominal += volume
            actual += volume
    return Volume(round(nominal, 6), round(actual, 6))


def shrink_injection_context(
    context: InjectionContext,
    remaining_ratio: float,
    extract_volume_ml: float,
    *,
    true_remaining_ratio: float | None = None,
    extract_true_volume_ml: float | None = None,
) -> None:
    actual_true_remaining_ratio = remaining_ratio if true_remaining_ratio is None else true_remaining_ratio
    context_true_sample_mass_g = context.sample_true_mass_g if context.sample_true_mass_g is not None else context.sample_mass_g
    context_true_extract_volume_ml = context.extract_true_volume_ml if context.extract_true_volume_ml is not None else context.extract_volume_ml
    context.foreign_matter_mass_mg *= actual_true_remaining_ratio
    context.sample_mass_g = round(context.sample_mass_g * remaining_ratio, 4)
    context.sample_true_mass_g = round(
        context_true_sample_mass_g * actual_true_remaining_ratio,
        6,
    )
    context.extract_volume_ml = round(extract_volume_ml, 3)
    context.extract_true_volume_ml = round(
        extract_true_volume_ml if extract_true_volume_ml is not None else context_true_extract_volume_ml * actual_true_remaining_ratio,
        6,
    )
    if context.istd_volume_ml:
        context.istd_volume_ml = round(context.istd_volume_ml * remaining_ratio, 4)
    if context.istd_true_volume_ml:
        context.istd_true_volume_ml = round(
            context.istd_true_volume_ml * actual_true_remaining_ratio,
            6,
        )


def lose_material(
    tool: WorkbenchTool,
    cause: LossCause,
    states: list[ProduceMaterialState],
    *,
    solid_shares: dict[str, float],
    liquid_share: float = 0.0,
) -> MaterialLoss:
    """Debit the local portions, never the stock in another vessel.

    Keep both ledgers by subtraction from the retained quantities. A lot record
    alongside its fractions describes those same grams, not a second inventory.
    """
    if any(not 0 <= share <= 1 for share in [liquid_share, *solid_shares.values()]):
        raise ValueError("Invalid material loss fraction")
    entry = MaterialLoss(cause, tool.id, tool.field_label_text or tool.label)
    phases = {state.id: state.material_state for state in states}
    lot_phases = {state.produce_lot_id: state.material_state for state in states}

    def debit(ledger: dict[str, float], key: str, amount: float, share: float) -> float:
        retained = round(amount * (1 - share), 6)
        if retained < amount:
            ledger[key] = round(ledger.get(key, 0) + amount - retained, 6)
        return retained

    if solid_shares:
        remaining: dict[str, float] = {}
        for f in tool.produce_fractions:
            key = f.produce_lot_id
            phase = phases.get(f.produce_material_state_id, lot_phases.get(key, "whole"))
            share = solid_shares.get(phase, 0.0)
            if share:
                f.true_mass_g = debit(entry.true_solid_g, key, f.true_mass_g if f.true_mass_g is not None else f.mass_g, share)
                f.mass_g = debit(entry.solid_g, key, f.mass_g, share)
                f.impurity_mass_mg = round(f.impurity_mass_mg * (1 - share), 6)
            remaining[key] = remaining.get(key, 0.0) + f.mass_g
        for lot in tool.produce_lots:
            if lot.id in remaining:
                if lot.id in entry.solid_g:
                    lot.total_mass_g = round(remaining[lot.id], 6)
                continue
            share = solid_shares.get(lot_phases.get(lot.id, "whole"), 0.0)
            if share:
                debit(entry.true_solid_g, lot.id, lot.total_mass_g, share)
                lot.total_mass_g = debit(entry.solid_g, lot.id, lot.total_mass_g, share)
        tool.produce_fractions = [f for f in tool.produce_fractions if f.mass_g or f.true_mass_g]
        tool.produce_lots = [lot for lot in tool.produce_lots if lot.total_mass_g]

    if liquid_share:
        before = volume_of(tool.liquids)
        for liquid in tool.liquids:
            actual = liquid.true_volume_ml if liquid.true_volume_ml is not None else liquid.volume_ml
            liquid.true_volume_ml = debit(entry.true_liquid_ml, liquid.liquid_id, actual, liquid_share)
            liquid.volume_ml = debit(entry.liquid_ml, liquid.liquid_id, liquid.volume_ml, liquid_share)
        tool.liquids = [lq for lq in tool.liquids if lq.volume_ml or lq.true_volume_ml]
        after = volume_of(tool.liquids)
        ctx = tool.injection_context
        if ctx is not None and before.nominal:
            old_mass = ctx.sample_true_mass_g if ctx.sample_true_mass_g is not None else ctx.sample_mass_g
            shrink_injection_context(
                ctx,
                after.nominal / before.nominal,
                after.nominal,
                true_remaining_ratio=after.actual / before.actual if before.actual else 0,
                extract_true_volume_ml=after.actual,
            )
            entry.dissolved_sample_equivalent_g = round(old_mass - (ctx.sample_true_mass_g or 0), 6)
            sync_extract_volume(tool)
        if not tool.liquids:
            tool.calibration_context = None
            tool.istd_phase_added = None
    return entry
