from copy import deepcopy
from dataclasses import replace
from typing import Literal

from pydantic import BaseModel, Field

from app.domain.matter import GROUND_POWDER_APPARENT_DENSITY_G_PER_ML, occupied_volume
from app.domain.models import Experiment, TransferPortion
from app.domain.spatula_rules import can_spatula_load_from_tool, can_spatula_pour_into_tool
from app.services.domain_services.base import WriteDomainService
from app.services.helpers.material_transfer import deliver, withdraw
from app.services.helpers.produce_canonical import (
    deposit_powder,
    finish_powder_transfer,
    get_tool_remaining_fill_capacity_ml,
    get_tool_total_powder_mass_g,
)
from app.services.helpers.tool_liquids import raise_if_quechers_unusable


class PourRequest(BaseModel):
    source_id: str
    target_id: str
    amount: float = Field(gt=0, le=2000, multiple_of=0.001)
    unit: Literal["g", "mL"]


class FreePourService(WriteDomainService[PourRequest]):
    def _run(self, experiment: Experiment, request: PourRequest) -> None:
        # Stage both halves on a copy so a rejected destination never drains the source.
        draft = replace(
            experiment,
            workbench=deepcopy(experiment.workbench),
            produce_material_states=deepcopy(experiment.produce_material_states),
            audit_log=list(experiment.audit_log),
            pending_journal_records=list(experiment.pending_journal_records),
        )
        slots = {s.tool.id: s for s in draft.workbench.slots if s.tool}
        if request.source_id not in slots or request.target_id not in slots:
            raise ValueError("Récipient introuvable.")
        source = slots[request.source_id].tool
        destination = slots[request.target_id]
        target = destination.tool
        if not source or not target or source is target or source.is_sealed or target.is_sealed:
            raise ValueError("Sélectionnez deux récipients ouverts.")
        raise_if_quechers_unusable(source)
        raise_if_quechers_unusable(target)
        states = draft.produce_material_states
        amount = request.amount
        dry = request.unit == "g"
        volume = amount / GROUND_POWDER_APPARENT_DENSITY_G_PER_ML if dry else amount
        if volume > get_tool_remaining_fill_capacity_ml(target, material_states=states):
            raise ValueError("Capacité insuffisante.")
        if dry:
            if source.liquids or not can_spatula_load_from_tool(source.tool_type) or not can_spatula_pour_into_tool(target.tool_type):
                raise ValueError("Transfert de poudre incompatible.")
            before = get_tool_total_powder_mass_g(source, material_states=states)
            if amount > before:
                raise ValueError("Masse insuffisante.")
            deposit_powder(draft, source.produce_fractions, target, amount, "workbench_tool", destination.id)
            finish_powder_transfer(source, target)
            if round(before - get_tool_total_powder_mass_g(source, material_states=states), 3) != amount:
                raise ValueError("Précision insuffisante pour ce mélange.")
        else:
            slurry_ids = {state.id for state in states if state.material_state == "slurry"}
            available = sum(item.volume_ml for item in source.liquids)
            if source.quechers_state.phase != "separated":
                available += sum(f.mass_g for f in source.produce_fractions if f.produce_material_state_id in slurry_ids)
            if amount > round(available, 6) or any(item.liquid_id in {"dry_ice_pellets", "quechers_salts"} for item in source.liquids):
                raise ValueError("Volume liquide insuffisant ou présence de solides.")
            portion = TransferPortion(capacity_ml=amount)
            moved = withdraw(draft, source, portion, amount, metered=False)
            if moved != amount:
                raise ValueError("Transfert incomplet.")
            deliver(draft, target, portion, amount)
            if portion.volume_ml or portion.produce_fractions or portion.liquids:
                raise ValueError("Transfert incomplet.")
        if occupied_volume(target, states).nominal > target.capacity_ml + 1e-6:
            raise ValueError("Capacité insuffisante pour la suspension.")
        experiment.workbench = draft.workbench
        experiment.produce_material_states = draft.produce_material_states
        experiment.audit_log = draft.audit_log
        experiment.pending_journal_records = draft.pending_journal_records
        experiment.audit_log.append(f"{source.label} → {target.label} · {amount:g} {request.unit}")
