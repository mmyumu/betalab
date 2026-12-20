import pytest

from app.domain.models import CalibrationContext, InjectionContext, WorkbenchLiquid
from app.services.domain_services.free_pour import FreePourService, PourRequest
from app.services.domain_services.lcmsms import _compute_calibration_responses
from app.services.domain_services.workbench import PlaceToolOnWorkbenchRequest, PlaceToolOnWorkbenchService
from app.services.experiment_service import ExperimentRuntimeService
from app.services.helpers.tool_liquids import add_liquid_to_tool
from app.services.physical_simulation_service import PhysicalSimulationService


def liquid(name, volume, actual, temp=20):
    return WorkbenchLiquid(name, name, name, volume, "blue", true_volume_ml=actual, temperature_c=temp)


@pytest.fixture
def bench(monkeypatch):
    service = ExperimentRuntimeService()
    eid = service.create_experiment().id
    for i in (1, 2):
        PlaceToolOnWorkbenchService(service).run(eid, PlaceToolOnWorkbenchRequest(slot_id=f"station_{i}", tool_id="centrifuge_tube_50ml"))
    experiment = service._require_experiment(eid)
    monkeypatch.setattr("random.gauss", lambda mean, sigma: mean)
    monkeypatch.setattr(PhysicalSimulationService, "draw_dispensed_volume", lambda ml: ml)
    return experiment, FreePourService(service)


def pour(bench, amount):
    exp, service = bench
    a, b = [s.tool for s in exp.workbench.slots]
    service._run(exp, PourRequest(source_id=a.id, target_id=b.id, amount=amount, unit="mL"))
    return [s.tool for s in exp.workbench.slots]


def test_standard_dilution_and_removal(bench):
    exp, _ = bench
    tube = exp.workbench.slots[0].tool
    tube.liquids = [liquid("calibration_solution", 1, 1)]
    tube.calibration_context = CalibrationContext(100, ["boscalid"])
    add_liquid_to_tool(exp, tube, liquid_id="ultrapure_water_rinse", volume_ml=1)
    assert _compute_calibration_responses(tube, tube.calibration_context)["boscalid"] == 50
    left, right = pour(bench, 2)
    assert left.calibration_context is None
    assert _compute_calibration_responses(right, right.calibration_context)["boscalid"] == 50


def test_standard_mixing_uses_actual_stock_volumes(bench):
    a, b = [s.tool for s in bench[0].workbench.slots]
    a.liquids = [liquid("calibration_solution", 1, 0.9)]
    b.liquids = [liquid("calibration_solution", 1, 1.1)]
    a.calibration_context = CalibrationContext(100, ["boscalid"])
    b.calibration_context = CalibrationContext(20, ["boscalid"])
    _, target = pour(bench, 1)
    assert target.calibration_context.level_ng_per_ml == 60
    assert _compute_calibration_responses(target, target.calibration_context)["boscalid"] == 56


def test_pour_conserves_actual_volume_and_heat_without_pipette_noise(bench, monkeypatch):
    monkeypatch.setattr(PhysicalSimulationService, "draw_dispensed_volume", lambda ml: pytest.fail("pipette used"))
    a, b = [s.tool for s in bench[0].workbench.slots]
    a.liquids = [liquid("water", 2, 1.8, 0)]
    b.liquids = [liquid("water", 1, 1.1, 40)]
    left, right = pour(bench, 1)
    assert left.liquids[0].true_volume_ml == 0.9
    assert right.liquids[0].true_volume_ml == 2
    assert right.liquids[0].temperature_c == pytest.approx(22)
    left, right = pour(bench, 1)
    assert not left.liquids
    assert right.liquids[0].true_volume_ml == 2.9


def test_extract_dilution_preserves_sample_and_contamination(bench):
    exp, _ = bench
    a, b = [s.tool for s in exp.workbench.slots]
    a.liquids = [liquid("acetonitrile_extraction", 2, 1.8)]
    a.injection_context = InjectionContext(a.id, 2, 2, {"boscalid": 1}, extract_true_volume_ml=1.8, foreign_matter_mass_mg=0.1)
    b.liquids = [liquid("ultrapure_water_rinse", 1, 1.1)]
    left, right = pour(bench, 1)
    add_liquid_to_tool(exp, right, liquid_id="ultrapure_water_rinse", volume_ml=1)
    assert right.injection_context.extract_true_volume_ml == pytest.approx(3)
    assert right.injection_context.sample_true_mass_g == pytest.approx(1)
    assert right.injection_context.foreign_matter_mass_mg == pytest.approx(0.05)
    assert left.injection_context.foreign_matter_mass_mg == pytest.approx(0.05)


def test_successive_supernatant_draws_do_not_reextract_pellet(bench):
    from app.domain.models import ProduceFraction, QuechersExtractionResult

    a = bench[0].workbench.slots[0].tool
    a.quechers_state.phase = "separated"
    a.quechers_extraction_result = QuechersExtractionResult(1, None, None)
    a.produce_fractions = [ProduceFraction("pellet", "lot", "state", 10)]
    a.liquids = [liquid("acetonitrile_extraction", 10, 10)]
    pour(bench, 1)
    left, right = pour(bench, 1)
    assert right.injection_context.sample_mass_g == pytest.approx(2)
    assert left.injection_context.sample_mass_g == pytest.approx(8)
    assert left.produce_fractions[0].mass_g == 10
    assert right.injection_context.weighing.extract_volume_ml == 10


def test_autosampler_draw_before_redilution(bench):
    from app.services.domain_services.lcmsms import _draw_injection_volume

    exp, _ = bench
    a = exp.workbench.slots[0].tool
    a.liquids = [liquid("acetonitrile_extraction", 1, 1)]
    a.injection_context = InjectionContext(a.id, 1, 1, {"boscalid": 1}, foreign_matter_mass_mg=0.1)
    _draw_injection_volume(a, 10)
    add_liquid_to_tool(exp, a, liquid_id="ultrapure_water_rinse", volume_ml=0.01)
    assert a.injection_context.sample_mass_g == pytest.approx(0.99)
    assert a.injection_context.extract_true_volume_ml == pytest.approx(1)


def test_weighted_residues_across_lots(bench):
    from app.domain.models import ProduceFraction, ProduceLot
    from app.services.helpers.extract import build_extract_injection_context

    exp, _ = bench
    a = exp.workbench.slots[0].tool
    a.produce_lots = [
        ProduceLot(id=k, label=k, produce_type="apple", total_mass_g=m, pesticide_residues={"boscalid": c})
        for k, m, c in [("a", 1, 10), ("b", 3, 30)]
    ]
    a.produce_fractions = [ProduceFraction(lot.id, lot.id, "state", lot.total_mass_g) for lot in a.produce_lots]
    assert build_extract_injection_context(exp, a, 1).effective_residues_ug_per_kg["boscalid"] == 25


def test_headspace_counts_wet_fractions_and_real_liquid_volume(bench):
    from app.domain.models import ProduceFraction, ProduceMaterialState
    from app.services.helpers.produce_canonical import get_tool_remaining_fill_capacity_ml

    exp, _ = bench
    a = exp.workbench.slots[0].tool
    states = [ProduceMaterialState("s", "lot", "slurry")]
    a.produce_fractions = [ProduceFraction("f", "lot", "s", 10, true_mass_g=9.5)]
    a.liquids = [liquid("water", 10, 10.1)]
    assert get_tool_remaining_fill_capacity_ml(a, material_states=states) == 30
    assert PhysicalSimulationService()._get_free_container_volume_ml(a, material_states=states) == pytest.approx(30.4)


def test_small_draw_with_multiple_components_is_conservative(bench):
    a = bench[0].workbench.slots[0].tool
    a.liquids = [liquid(name, 1, 1) for name in "abc"]
    for _ in range(10):
        left, right = pour(bench, 0.001)
    assert sum(item.volume_ml for item in right.liquids) == pytest.approx(0.01)
    for first, second in zip(left.liquids, right.liquids, strict=True):
        assert first.true_volume_ml + second.true_volume_ml == pytest.approx(1)


def test_rejected_mix_is_atomic(bench):
    a, b = [s.tool for s in bench[0].workbench.slots]
    a.liquids = [liquid("calibration_solution", 1, 1)]
    a.calibration_context = CalibrationContext(100, ["boscalid"])
    b.injection_context = InjectionContext(b.id, 1, 1, {"boscalid": 1})
    with pytest.raises(ValueError):
        pour(bench, 1)
    assert bench[0].workbench.slots[0].tool.liquids[0].volume_ml == 1
    assert not bench[0].workbench.slots[1].tool.liquids


def test_powder_pour_keeps_cold_grains_and_handles_rounding(bench):
    from app.domain.models import ProduceFraction, ProduceMaterialState

    exp, _ = bench
    a = exp.workbench.slots[0].tool
    for key in "abc":
        exp.produce_material_states.append(ProduceMaterialState(key, key, "ground"))
        a.produce_fractions.append(ProduceFraction(key, key, key, 1, temperature_c=-40))
    a.tool_type = "storage_jar"
    b = exp.workbench.slots[1].tool
    bench[1]._run(exp, PourRequest(source_id=a.id, target_id=b.id, amount=1, unit="g"))
    left, right = [s.tool for s in exp.workbench.slots]
    assert sum(f.mass_g for f in left.produce_fractions) == pytest.approx(2)
    assert sum(f.mass_g for f in right.produce_fractions) == pytest.approx(1)
    assert all(f.temperature_c == -40 for f in right.produce_fractions)


def test_extract_shortcut_moves_real_liquid(bench):
    from app.domain.models import ProduceFraction, QuechersExtractionResult
    from app.services.domain_services.lcmsms import PourExtractToVialRequest, PourExtractToVialService

    exp, _ = bench
    a, b = [s.tool for s in exp.workbench.slots]
    a.quechers_state.phase = "separated"
    a.quechers_extraction_result = QuechersExtractionResult(1, None, None)
    a.produce_fractions = [ProduceFraction("pellet", "lot", "state", 10)]
    a.liquids = [liquid("acetonitrile_extraction", 10, 10)]
    b.tool_type = "sample_vial"
    b.capacity_ml = 2
    PourExtractToVialService(bench[1]._runtime)._run(exp, PourExtractToVialRequest(a.id, b.id))
    assert a.liquids[0].volume_ml == 9
    assert b.liquids[0].volume_ml == 1
    assert b.injection_context.sample_mass_g == 1


def test_empty_powder_jar_stays_empty_after_resync(bench):
    from app.domain.models import ProduceFraction, ProduceLot, ProduceMaterialState
    from app.services.helpers.produce_canonical import sync_canonical_produce_model

    exp, service = bench
    a, b = [s.tool for s in exp.workbench.slots]
    a.tool_type = "storage_jar"
    exp.produce_material_states = [ProduceMaterialState("s", "lot", "ground")]
    a.produce_lots = [ProduceLot("lot", "Apple", "apple", 5, pesticide_residues={"boscalid": 25})]
    a.produce_fractions = [ProduceFraction("f", "lot", "s", 5)]
    service._run(exp, PourRequest(source_id=a.id, target_id=b.id, amount=5, unit="g"))
    sync_canonical_produce_model(exp)
    a, b = [s.tool for s in exp.workbench.slots]
    assert not a.produce_fractions
    assert b.produce_lots[0].pesticide_residues["boscalid"] == 25
    assert sum(f.mass_g for f in b.produce_fractions) == 5
