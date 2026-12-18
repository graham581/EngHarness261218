"""Billing kill switch: decide from a budget notification whether to cut billing.

Google Cloud budgets publish their running cost to Pub/Sub several times a day.
The kill switch disables billing on the project once that cost reaches the cap
(AUD 400). These tests pin down the decision before the code exists (TDD red).
"""

import base64
import json

import pytest

from ops.killswitch.decision import (
    BudgetUpdate,
    CurrencyMismatchError,
    over_cap,
    parse_message,
)


def pubsub_message(payload: dict[str, object]) -> dict[str, str]:
    """A Pub/Sub message as the function receives it: JSON, base64-encoded."""
    return {"data": base64.b64encode(json.dumps(payload).encode()).decode()}


def test_parses_a_budget_notification() -> None:
    # Shape documented in "Manage programmatic budget alert notifications"
    # (cloud.google.com/billing/docs/how-to/budgets-programmatic-notifications).
    message = pubsub_message(
        {
            "budgetDisplayName": "EngHarness PLE budget",
            "alertThresholdExceeded": 0.9,
            "costAmount": 412.37,
            "costIntervalStart": "2026-12-01T08:00:00Z",
            "budgetAmount": 450.0,
            "budgetAmountType": "SPECIFIED_AMOUNT",
            "currencyCode": "AUD",
        }
    )

    assert parse_message(message) == BudgetUpdate(
        budget="EngHarness PLE budget", cost=412.37, currency="AUD"
    )


def test_a_message_without_a_cost_is_rejected() -> None:
    with pytest.raises(ValueError, match="costAmount"):
        parse_message(pubsub_message({"budgetDisplayName": "x", "currencyCode": "AUD"}))


@pytest.mark.parametrize(
    ("cost", "expected"),
    [(0.0, False), (399.99, False), (400.0, True), (1250.0, True)],
)
def test_billing_is_cut_at_or_above_the_cap(cost: float, expected: bool) -> None:
    update = BudgetUpdate(budget="b", cost=cost, currency="AUD")

    assert over_cap(update, cap=400.0, currency="AUD") is expected


def test_a_different_currency_is_an_error_not_a_guess() -> None:
    update = BudgetUpdate(budget="b", cost=500.0, currency="USD")

    with pytest.raises(CurrencyMismatchError, match="USD"):
        over_cap(update, cap=400.0, currency="AUD")
