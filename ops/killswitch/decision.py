"""Decide from a budget notification whether the project is over its spending cap.

Pure logic, standard library only, so it is tested locally and deployed as-is.
"""

import base64
import json
from dataclasses import dataclass


@dataclass(frozen=True)
class BudgetUpdate:
    budget: str
    cost: float
    currency: str


class CurrencyMismatchError(ValueError):
    """The notification's currency is not the cap's currency."""


def parse_message(message: dict[str, str]) -> BudgetUpdate:
    """Read a Pub/Sub budget notification (base64-encoded JSON in "data")."""
    payload = json.loads(base64.b64decode(message["data"]))
    if "costAmount" not in payload:
        raise ValueError(f"budget notification has no costAmount: {payload}")
    return BudgetUpdate(
        budget=str(payload.get("budgetDisplayName", "")),
        cost=float(payload["costAmount"]),
        currency=str(payload["currencyCode"]),
    )


def over_cap(update: BudgetUpdate, cap: float, currency: str) -> bool:
    if update.currency != currency:
        raise CurrencyMismatchError(
            f"budget reports {update.currency}, but the cap is in {currency}"
        )
    return update.cost >= cap
