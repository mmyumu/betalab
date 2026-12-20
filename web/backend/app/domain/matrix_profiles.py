"""How much matrix a commodity carries into the electrospray, and when it elutes.

Ion suppression is not a property of the instrument: it is a property of what
was extracted. An apple is mostly water and sugar, and the middle of its
gradient is comparatively clean. A lemon adds citric acid near the void and peel
terpenes among the waxes, so the same matrix load competes far harder for
charge. Two extracts injected at one gram per millilitre therefore do not lose
the same fraction of their signal, and an internal standard that corrects one
commodity well corrects the other badly.

This module only says what each commodity is made of. The physics that consumes
these numbers lives in :class:`PhysicalSimulationService`.
"""

from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class MatrixProfile:
    """The matrix a commodity puts in front of the detector.

    ``suppression_coefficient`` sets how hard a gram per millilitre competes for
    charge overall. The two gaussians say *when* the matrix arrives: one at the
    void for polar sugars and acids, one late in the gradient for waxes, lipids
    and essential oils. Everything here is a **pedagogical placeholder** — the
    shape is real, the numbers are chosen to land in the range routinely
    reported for each commodity family.
    """

    produce_type: str
    suppression_coefficient: float
    early_weight: float
    early_sigma_s: float
    late_weight: float
    late_center_s: float
    late_sigma_s: float


#: Pome fruit: water and sugar, a modest wax cuticle, nothing remarkable late.
#: These are the numbers the simulation was calibrated on, so apple is the
#: reference every other commodity is read against.
APPLE_MATRIX_PROFILE = MatrixProfile(
    produce_type="apple",
    suppression_coefficient=0.33,
    early_weight=1.6,
    early_sigma_s=90.0,
    late_weight=1.2,
    late_center_s=620.0,
    late_sigma_s=110.0,
)

#: Citrus: markedly worse than pome fruit on both ends. Citric acid and sugars
#: pile up at the void, and the peel carries essential oils — limonene and its
#: relatives — that come off among the waxes in quantity. A late-eluting
#: pesticide is hit roughly twice as hard here as in apple, and the internal
#: standard, eluting mid-run, cannot follow it there.
LEMON_MATRIX_PROFILE = MatrixProfile(
    produce_type="lemon",
    suppression_coefficient=0.52,
    early_weight=2.4,
    early_sigma_s=100.0,
    late_weight=2.6,
    late_center_s=600.0,
    late_sigma_s=130.0,
)

MATRIX_PROFILES: dict[str, MatrixProfile] = {profile.produce_type: profile for profile in (APPLE_MATRIX_PROFILE, LEMON_MATRIX_PROFILE)}


def get_matrix_profile(produce_type: str) -> MatrixProfile:
    """Resolve a commodity's matrix, falling back to apple for anything unknown.

    An extract snapshotted before this field existed names no commodity, and the
    only commodity that existed then was apple.
    """
    return MATRIX_PROFILES.get(produce_type, APPLE_MATRIX_PROFILE)
