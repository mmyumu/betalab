from __future__ import annotations

from dataclasses import dataclass

from app.domain.journal_codes import JournalCode
from app.domain.models import Experiment
from app.services.domain_services.base import ExperimentRuntime, WriteDomainService
from app.services.domain_services.lcmsms import _find_tool_anywhere
from app.services.helpers.material_transfer import deliver, withdraw
from app.services.journal_refs import tool_ref
from app.services.journal_service import record_journal


@dataclass(frozen=True, slots=True)
class AspiratePipetteRequest:
    source_tool_id: str
    delta_volume_ml: float


@dataclass(frozen=True, slots=True)
class DispensePipetteRequest:
    target_tool_id: str
    delta_volume_ml: float


def _validate_positive_volume(volume_ml: float) -> None:
    if volume_ml <= 0:
        raise ValueError("Pipette volume must be positive.")


class AspiratePipetteService(WriteDomainService[AspiratePipetteRequest]):
    def __init__(self, runtime: ExperimentRuntime) -> None:
        super().__init__(runtime)

    def _run(self, experiment: Experiment, request: AspiratePipetteRequest) -> None:
        _validate_positive_volume(request.delta_volume_ml)
        source = _find_tool_anywhere(experiment, request.source_tool_id)
        if source is None:
            raise ValueError("Pipette source not found.")
        if source.is_sealed:
            raise ValueError(f"Open {source.label} before aspirating.")
        requested_ml = withdraw(experiment, source, experiment.pipette, request.delta_volume_ml, metered=True)
        if not requested_ml:
            return
        record_journal(
            experiment,
            JournalCode.PIPETTE_ASPIRATED,
            volume=f"{requested_ml:.3f}",
            source=tool_ref(source),
        )


class DispensePipetteService(WriteDomainService[DispensePipetteRequest]):
    def __init__(self, runtime: ExperimentRuntime) -> None:
        super().__init__(runtime)

    def _run(self, experiment: Experiment, request: DispensePipetteRequest) -> None:
        _validate_positive_volume(request.delta_volume_ml)
        target = _find_tool_anywhere(experiment, request.target_tool_id)
        if target is None:
            raise ValueError("Pipette target not found.")
        dispensed_ml = deliver(experiment, target, experiment.pipette, request.delta_volume_ml)
        record_journal(
            experiment,
            JournalCode.PIPETTE_DISPENSED,
            volume=f"{dispensed_ml:.3f}",
            target=tool_ref(target),
        )
