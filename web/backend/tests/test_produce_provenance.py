"""Where a lot came from, as a typed record rather than a guess at its label.

The tutorial has to point at *the* lot the learner received. It used to take the
first lot whose material state matched, which is the right lot only as long as
there is exactly one — and silently the wrong one as soon as a second is created
from the basket.
"""

from __future__ import annotations

from app.schemas.experiment import ProduceLotSchema
from app.services.domain_services.workspace import CreateProduceLotRequest, CreateProduceLotService
from app.services.experiment_repository import _deserialize_produce_lot
from app.services.experiment_service import ExperimentRuntimeService
from app.services.received_sample_generation import build_received_sampling_bag


class TestALotKnowsHowItCameToExist:
    def test_the_lot_in_the_reception_bag_came_through_reception(self) -> None:
        bag = build_received_sampling_bag()

        assert [lot.provenance for lot in bag.produce_lots] == ["reception"]

    def test_a_lot_created_from_the_basket_did_not(self) -> None:
        """Material the learner conjures is not a received sample."""
        service = ExperimentRuntimeService()
        experiment = service.create_experiment()

        updated = CreateProduceLotService(service).run(experiment.id, CreateProduceLotRequest(produce_type="apple"))

        assert [lot.provenance for lot in updated.workspace.produce_basket_lots] == ["conjured"]

    def test_provenance_survives_a_reload(self) -> None:
        schema = ProduceLotSchema.model_validate(build_received_sampling_bag().produce_lots[0], from_attributes=True)

        assert _deserialize_produce_lot(schema).provenance == "reception"

    def test_a_lot_persisted_before_provenance_existed_is_not_treated_as_received(self) -> None:
        """Old data names no provenance, and must not be mistaken for the sample."""
        schema = ProduceLotSchema.model_validate({"id": "lot_1", "label": "Apple lot 1", "produce_type": "apple", "total_mass_g": 100.0})

        assert schema.provenance == "conjured"
