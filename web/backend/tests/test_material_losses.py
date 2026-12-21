import pytest

from app.domain.models import ProduceFraction, ProduceLot, ProduceMaterialState, QuechersExtractionResult, WorkbenchLiquid
from app.services.domain_services.centrifuge import EmptyRequest, StartCentrifugeCycleService
from app.services.domain_services.lcmsms import _compute_sample_responses
from app.services.domain_services.vortex import EmptyRequest as VortexRequest
from app.services.domain_services.vortex import StartVortexCycleService
from app.services.domain_services.workbench import (
    OpenWorkbenchToolService,
    PlaceToolOnWorkbenchRequest,
    PlaceToolOnWorkbenchService,
    WorkbenchSlotRequest,
)
from app.services.domain_services.workspace import advance_workspace_cryogenics_state
from app.services.experiment_repository import SqliteExperimentRepository
from app.services.experiment_service import ExperimentRuntimeService


@pytest.fixture
def lab(tmp_path):
    repo = SqliteExperimentRepository(str(tmp_path / "losses.sqlite"))
    runtime = ExperimentRuntimeService(repository=repo)
    eid = runtime.create_experiment().id
    PlaceToolOnWorkbenchService(runtime).run(eid, PlaceToolOnWorkbenchRequest(slot_id="station_1", tool_id="centrifuge_tube_50ml"))
    exp = runtime._require_experiment(eid)
    tube = exp.workbench.slots[0].tool
    assert tube is not None
    exp.produce_material_states = [ProduceMaterialState("s", "apple", "slurry")]
    tube.produce_fractions = [ProduceFraction("f", "apple", "s", 10, true_mass_g=9.8, impurity_mass_mg=1)]
    tube.produce_lots = [ProduceLot("apple", "Pommes", "apple", 10, pesticide_residues={"boscalid": 100})]
    tube.liquids = [
        WorkbenchLiquid("a", "acetonitrile_extraction", "ACN", 9, "blue", true_volume_ml=8.9),
        WorkbenchLiquid("b", "istd_solution", "ISTD", 1, "green", true_volume_ml=1.1),
    ]
    return runtime, exp, tube, repo


def mount(exp, tube, name):
    exp.workbench.slots[0].tool = None
    next(w for w in exp.workspace.widgets if w.id == name).tool = tube


def test_pressure_loss_debits_local_fraction_even_without_lot(lab):
    runtime, exp, tube, _ = lab
    exp.produce_material_states[0].material_state = "ground"
    tube.produce_lots = []
    tube.liquids = []
    tube.is_sealed = True
    tube.internal_pressure_bar = 3
    OpenWorkbenchToolService(runtime)._run(exp, WorkbenchSlotRequest("station_1"))
    assert tube.produce_fractions[0].mass_g == 9
    assert tube.produce_fractions[0].true_mass_g == pytest.approx(8.82)
    assert tube.produce_fractions[0].impurity_mass_mg == pytest.approx(0.9)
    assert exp.material_losses[0].solid_g == {"apple": 1}
    assert exp.material_losses[0].true_solid_g == {"apple": 0.98}


def test_open_vortex_loss_survives_reload_without_exposing_hidden_errors(lab):
    runtime, exp, tube, repo = lab
    mount(exp, tube, "vortex")
    StartVortexCycleService(runtime)._run(exp, VortexRequest())
    advance_workspace_cryogenics_state(exp, 3000)
    advance_workspace_cryogenics_state(exp, 3000)
    assert len(exp.material_losses) == 1
    entry = exp.material_losses[0]
    assert entry.cause == "vortexed_open"
    assert tube.produce_fractions[0].mass_g + entry.solid_g["apple"] == pytest.approx(10)
    assert tube.produce_lots[0].total_mass_g == tube.produce_fractions[0].mass_g
    assert entry.true_liquid_ml["istd_solution"] + tube.liquids[1].true_volume_ml == pytest.approx(1.1)
    public = runtime._persist_mutation_and_to_schema(exp).model_dump()["material_losses"][0]
    assert "true_liquid_ml" not in public and "true_solid_g" not in public
    assert repo.load(exp.id).material_losses == exp.material_losses


def test_open_spin_removes_solution_once_preserving_istd_ratio(lab, monkeypatch):
    runtime, exp, tube, _ = lab
    mount(exp, tube, "centrifuge")
    tube.quechers_state.phase = "mixed"
    tube.istd_phase_added = "pre_solvent"
    tube.quechers_extraction_result = QuechersExtractionResult(0.8, 0.8, "pre_solvent", 1)
    StartCentrifugeCycleService(runtime)._run(exp, EmptyRequest())
    for _ in range(3):
        advance_workspace_cryogenics_state(exp, 5000)
    assert sum(liquid.volume_ml for liquid in tube.liquids) == pytest.approx(0.5)
    assert tube.produce_fractions[0].mass_g == 10
    assert len(exp.material_losses) == 1
    assert sum(exp.material_losses[0].liquid_ml.values()) == pytest.approx(9.5)
    ctx = tube.injection_context
    assert ctx.sample_true_mass_g == pytest.approx(0.49)
    assert ctx.istd_true_volume_ml == pytest.approx(0.055)
    assert ctx.weighing.sample_mass_g == 10
    monkeypatch.setattr("random.gauss", lambda mean, sigma: mean)
    from app.services.physical_simulation_service import PhysicalSimulationService

    monkeypatch.setattr(PhysicalSimulationService, "matrix_suppression_factor", lambda *a, **kw: 1)
    from app.domain.mrm_reference import INTERNAL_STANDARD_COMPOUND_ID

    responses = _compute_sample_responses(ctx)
    assert responses["boscalid"] / responses[INTERNAL_STANDARD_COMPOUND_ID] == pytest.approx(9.8 / 1.1)


def test_late_istd_has_a_signal_but_does_not_inherit_extraction_losses(lab, monkeypatch):
    from app.domain.models import InjectionContext
    from app.domain.mrm_reference import INTERNAL_STANDARD_COMPOUND_ID
    from app.services.helpers.tool_liquids import add_liquid_to_tool, remove_liquid_from_tool
    from app.services.physical_simulation_service import PhysicalSimulationService

    _, exp, tube, _ = lab
    tube.produce_lots = []
    tube.produce_fractions = []
    tube.liquids = tube.liquids[:1]
    tube.injection_context = InjectionContext(tube.id, 9, 9, {"boscalid": 100}, extraction_result=QuechersExtractionResult(0.5, None, None))
    monkeypatch.setattr("random.gauss", lambda mean, sigma: mean)
    monkeypatch.setattr(PhysicalSimulationService, "matrix_suppression_factor", lambda *a, **kw: 1)
    monkeypatch.setattr(PhysicalSimulationService, "draw_dispensed_volume", lambda ml: ml)
    add_liquid_to_tool(exp, tube, liquid_id="istd_solution", volume_ml=1)
    responses = _compute_sample_responses(tube.injection_context)
    assert responses[INTERNAL_STANDARD_COMPOUND_ID] == pytest.approx(100 / 9.9)
    assert responses["boscalid"] / responses[INTERNAL_STANDARD_COMPOUND_ID] == pytest.approx(4.5)
    remove_liquid_from_tool(tube, tube.liquids[1])
    assert INTERNAL_STANDARD_COMPOUND_ID not in _compute_sample_responses(tube.injection_context)


def test_last_spatula_keeps_lot_across_reload_and_records_discard(lab):
    from app.services.domain_services.workbench import DiscardSpatulaService
    from app.services.helpers.produce_canonical import pour_spatula_into_tool, split_tool_powder_into_spatula

    runtime, exp, tube, repo = lab
    exp.produce_material_states[0].material_state = "ground"
    tube.liquids = []
    split_tool_powder_into_spatula(tube, exp.spatula, loaded_mass_g=10, material_states=exp.produce_material_states)
    runtime._persist_mutation_and_to_schema(exp)
    restored = repo.load(exp.id)
    container = restored.workbench.slots[0].tool
    assert not container.produce_fractions
    pour_spatula_into_tool(restored, restored.spatula, container, transferred_mass_g=9.7, location_kind="workbench_tool", location_id="station_1")
    DiscardSpatulaService(runtime)._run(restored, None)
    runtime._persist_mutation_and_to_schema(restored)
    checked = repo.load(exp.id)
    target = checked.workbench.slots[0].tool
    assert target.produce_lots[0].pesticide_residues["boscalid"] == 100
    assert target.produce_fractions[0].mass_g == pytest.approx(9.7)
    loss = checked.material_losses[0]
    assert loss.cause == "spatula_discard"
    assert loss.solid_g["apple"] == pytest.approx(0.3)
    assert loss.true_solid_g["apple"] + target.produce_fractions[0].true_mass_g == pytest.approx(9.8)


def test_mixed_istd_spikes_keep_their_own_recovery_through_transfer_and_reload(lab, monkeypatch):
    from app.domain.models import InjectionContext
    from app.domain.mrm_reference import INTERNAL_STANDARD_COMPOUND_ID
    from app.services.domain_services.free_pour import FreePourService, PourRequest
    from app.services.helpers.tool_liquids import add_liquid_to_tool
    from app.services.physical_simulation_service import PhysicalSimulationService

    runtime, exp, tube, repo = lab
    tube.produce_lots = []
    tube.produce_fractions = []
    tube.injection_context = InjectionContext(
        tube.id,
        9,
        10,
        {"boscalid": 100},
        extraction_result=QuechersExtractionResult(0.5, 0.5, "pre_solvent"),
        istd_volume_ml=1,
        istd_true_volume_ml=1.1,
    )
    monkeypatch.setattr("random.gauss", lambda mean, sigma: mean)
    monkeypatch.setattr(PhysicalSimulationService, "matrix_suppression_factor", lambda *a, **kw: 1)
    monkeypatch.setattr(PhysicalSimulationService, "draw_dispensed_volume", lambda ml: 0.9)
    add_liquid_to_tool(exp, tube, liquid_id="istd_solution", volume_ml=1)
    PlaceToolOnWorkbenchService(runtime).run(exp.id, PlaceToolOnWorkbenchRequest(slot_id="station_2", tool_id="sample_vial_lcms"))
    vial = exp.workbench.slots[1].tool
    saved = FreePourService(runtime).run(exp.id, PourRequest(source_id=tube.id, target_id=vial.id, amount=1.1, unit="mL"))
    saved_vial = saved.workbench.slots[1].tool
    assert saved_vial is not None and saved_vial.injection_context is not None
    assert saved_vial.injection_context.has_late_istd
    restored = repo.load(exp.id)
    for slot in restored.workbench.slots:
        ctx = slot.tool.injection_context
        assert ctx.late_istd_fraction == pytest.approx(0.45)
        responses = _compute_sample_responses(ctx)
        assert responses[INTERNAL_STANDARD_COMPOUND_ID] == pytest.approx((1.1 * 0.5 + 0.9) * 100 / 10.9, rel=1e-5)
