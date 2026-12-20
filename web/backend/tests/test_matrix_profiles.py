"""Suppression is a property of the commodity, not a constant of the instrument."""

from __future__ import annotations

import random

import pytest

from app.domain.matrix_profiles import (
    APPLE_MATRIX_PROFILE,
    LEMON_MATRIX_PROFILE,
    get_matrix_profile,
)
from app.domain.models import InjectionContext
from app.services.domain_services.lcmsms import _compute_sample_responses
from app.services.helpers.material_transfer import _scaled_injection_context
from app.services.physical_simulation_service import PhysicalSimulationService

#: Boscalid, mid-gradient where the matrix is thinnest.
CLEAN_MIDDLE_S = 402.0
#: Deltamethrin, out among the waxes and the peel oils.
LATE_S = 612.0
#: The internal standard elutes mid-run, near the clean part of the gradient.
ISTD_S = 396.0


def _suppression(profile, retention_time_s: float, matrix_load: float = 1.0) -> float:
    return PhysicalSimulationService.matrix_suppression_factor(matrix_load, retention_time_s, profile=profile)


class TestTheCommodityDecidesTheSuppression:
    def test_pure_solvent_is_never_suppressed_whatever_the_commodity(self) -> None:
        """A calibration standard carries no matrix, so it carries no profile effect."""
        for profile in (APPLE_MATRIX_PROFILE, LEMON_MATRIX_PROFILE):
            assert _suppression(profile, CLEAN_MIDDLE_S, matrix_load=0.0) == 1.0

    def test_lemon_suppresses_harder_than_apple_at_equal_load(self) -> None:
        """Same gram per millilitre, more competition for charge."""
        assert _suppression(LEMON_MATRIX_PROFILE, CLEAN_MIDDLE_S) < _suppression(APPLE_MATRIX_PROFILE, CLEAN_MIDDLE_S)

    def test_the_gap_is_widest_where_the_peel_oils_elute(self) -> None:
        """Citrus terpenes come off among the waxes; apple has little to put there."""
        middle_gap = _suppression(APPLE_MATRIX_PROFILE, CLEAN_MIDDLE_S) - _suppression(LEMON_MATRIX_PROFILE, CLEAN_MIDDLE_S)
        late_gap = _suppression(APPLE_MATRIX_PROFILE, LATE_S) - _suppression(LEMON_MATRIX_PROFILE, LATE_S)

        assert late_gap > middle_gap

    def test_diluting_recovers_response_in_both_commodities(self) -> None:
        for profile in (APPLE_MATRIX_PROFILE, LEMON_MATRIX_PROFILE):
            assert _suppression(profile, LATE_S, matrix_load=0.1) > _suppression(profile, LATE_S, matrix_load=1.0)


class TestTheStandardCorrectsCitrusWorse:
    """The pedagogical payload: one internal standard, two commodities, two biases."""

    def _corrected_ratio(self, profile, retention_time_s: float) -> float:
        return _suppression(profile, retention_time_s) / _suppression(profile, ISTD_S)

    def test_a_co_eluting_compound_is_corrected_in_both(self) -> None:
        for profile in (APPLE_MATRIX_PROFILE, LEMON_MATRIX_PROFILE):
            assert self._corrected_ratio(profile, CLEAN_MIDDLE_S) == pytest.approx(1.0, abs=0.03)

    def test_a_late_compound_keeps_a_far_worse_bias_in_lemon(self) -> None:
        """What a solvent gamme and a mid-run standard cannot rescue."""
        assert self._corrected_ratio(LEMON_MATRIX_PROFILE, LATE_S) < self._corrected_ratio(APPLE_MATRIX_PROFILE, LATE_S)


class TestResolvingACommodity:
    def test_a_known_commodity_gets_its_own_matrix(self) -> None:
        assert get_matrix_profile("lemon") is LEMON_MATRIX_PROFILE

    def test_anything_unknown_falls_back_to_apple(self) -> None:
        """An extract snapshotted before commodities existed was an apple."""
        assert get_matrix_profile("") is APPLE_MATRIX_PROFILE
        assert get_matrix_profile("durian") is APPLE_MATRIX_PROFILE


class TestTheExtractRemembersItsCommodity:
    """A profile nobody attaches to an extract changes nothing."""

    def _context(self, produce_type: str) -> InjectionContext:
        return InjectionContext(
            source_tube_id="tube_1",
            sample_mass_g=10.0,
            sample_true_mass_g=10.0,
            extract_volume_ml=10.0,
            extract_true_volume_ml=10.0,
            effective_residues_ug_per_kg={"deltamethrin": 100.0},
            produce_type=produce_type,
        )

    def test_the_same_residue_reads_lower_out_of_a_lemon(self) -> None:
        """Identical mass, identical volume, identical residue — different matrix."""
        random.seed(7)
        apple = _compute_sample_responses(self._context("apple"))
        random.seed(7)
        lemon = _compute_sample_responses(self._context("lemon"))

        assert lemon["deltamethrin"] < apple["deltamethrin"]

    def test_an_aliquot_keeps_the_commodity_it_was_split_from(self) -> None:
        """Splitting an extract does not turn a lemon into an apple."""
        aliquot = _scaled_injection_context(self._context("lemon"), 0.1, 1.0)

        assert aliquot.produce_type == "lemon"

    def test_an_extract_defaults_to_apple_when_nothing_says_otherwise(self) -> None:
        assert (
            InjectionContext(
                source_tube_id="tube_1",
                sample_mass_g=10.0,
                extract_volume_ml=10.0,
                effective_residues_ug_per_kg={},
            ).produce_type
            == "apple"
        )
