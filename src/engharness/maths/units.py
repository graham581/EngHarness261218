"""Units and dimensions: every number in the maths engine carries its unit.

All quantities come from one shared Pint registry, so they can be combined and
converted freely. A quantity with the wrong kind of unit (a mass where a force
is expected) or an unknown unit raises UnitMismatchError instead of flowing
silently into a calculation.

Pint's own type hints are incomplete, so callers see `Quantity`, a small typed
protocol covering what the engine uses, and never Pint's types directly.
"""

from typing import Protocol, Self, cast

import pint


class Quantity(Protocol):
    """A magnitude with a unit."""

    @property
    def magnitude(self) -> float: ...

    @property
    def dimensionality(self) -> object: ...

    def to(self, unit: str) -> Self: ...

    def check(self, dimension: str) -> bool: ...

    def __mul__(self, other: Self) -> Self: ...


REGISTRY = pint.UnitRegistry()


class UnitMismatchError(ValueError):
    """A unit is unknown, or a quantity has the wrong dimension."""


def quantity(magnitude: float, unit: str) -> Quantity:
    """Return `magnitude` in `unit`, e.g. quantity(12.5, "kN")."""
    try:
        return cast(Quantity, REGISTRY.Quantity(magnitude, unit))
    except pint.UndefinedUnitError as error:
        raise UnitMismatchError(f"unknown unit {unit!r}") from error


def require_dimension(value: Quantity, expected: str) -> Quantity:
    """Return `value` unchanged if it has dimension `expected` (e.g. "force")."""
    if not value.check(f"[{expected}]"):
        raise UnitMismatchError(f"expected {expected}, got {value.dimensionality}")
    return value
