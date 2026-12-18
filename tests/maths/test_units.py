"""Unit consistency in the maths engine.

The maths engine refuses to let a number with the wrong kind of unit flow into a
calculation: a mass can never be used where a force is expected. These tests
define that contract before the engine exists (TDD red step).
"""

import pytest
from hypothesis import given
from hypothesis import strategies as st

from engharness.maths.units import UnitMismatchError, quantity, require_dimension


def test_kilonewton_is_accepted_as_a_force() -> None:
    load = quantity(12.5, "kN")

    assert require_dimension(load, "force") is load


def test_mass_is_rejected_where_a_force_is_expected() -> None:
    mass = quantity(1000, "kg")

    with pytest.raises(UnitMismatchError, match=r"expected force.*got.*mass"):
        require_dimension(mass, "force")


def test_unknown_unit_is_rejected() -> None:
    with pytest.raises(UnitMismatchError, match="furlongz"):
        quantity(1, "furlongz")


def test_weight_of_one_tonne_mass() -> None:
    # Golden value: W = m * g_n with standard gravity g_n = 9.80665 m/s^2 exactly
    # (BIPM, The International System of Units, 9th edition, 2019).
    weight = quantity(1, "t") * quantity(9.80665, "m/s^2")

    in_kilonewtons = require_dimension(weight, "force").to("kN").magnitude

    assert in_kilonewtons == pytest.approx(9.80665)


@given(st.floats(min_value=-1e9, max_value=1e9, allow_nan=False))
def test_unit_conversion_round_trip_preserves_value(value: float) -> None:
    moment = quantity(value, "kN*m")

    round_trip = moment.to("N*mm").to("kN*m").magnitude

    assert round_trip == pytest.approx(value, rel=1e-12, abs=1e-12)
