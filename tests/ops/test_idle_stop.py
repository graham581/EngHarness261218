"""Idle auto-stop for the GCP eval VM.

The VM costs money every minute it runs, so it stops itself once nothing has
happened on it for a while. "Something happening" means an eval or kit command
is running, a Docker container is up, or someone is logged in. These tests pin
down that decision before the code exists (TDD red step).
"""

import pytest

from ops.idle_stop import Activity, is_busy, next_idle_since, should_stop

QUIET = Activity(eval_running=False, containers=0, logins=0)
LIMIT = 30 * 60  # seconds


@pytest.mark.parametrize(
    "activity",
    [
        Activity(eval_running=True, containers=0, logins=0),
        Activity(eval_running=False, containers=2, logins=0),
        Activity(eval_running=False, containers=0, logins=1),
    ],
)
def test_any_eval_container_or_login_counts_as_busy(activity: Activity) -> None:
    assert is_busy(activity)


def test_nothing_running_and_nobody_logged_in_is_idle() -> None:
    assert not is_busy(QUIET)


def test_idle_clock_starts_at_the_first_quiet_check() -> None:
    assert next_idle_since(busy=False, idle_since=None, now=1000.0) == 1000.0


def test_idle_clock_keeps_its_start_while_still_quiet() -> None:
    assert next_idle_since(busy=False, idle_since=1000.0, now=1300.0) == 1000.0


def test_any_activity_resets_the_idle_clock() -> None:
    assert next_idle_since(busy=True, idle_since=1000.0, now=1300.0) is None


def test_stops_once_idle_for_the_full_limit() -> None:
    assert should_stop(idle_since=1000.0, now=1000.0 + LIMIT, limit=LIMIT)


def test_keeps_running_just_before_the_limit() -> None:
    assert not should_stop(idle_since=1000.0, now=1000.0 + LIMIT - 1, limit=LIMIT)


def test_never_stops_while_busy() -> None:
    assert not should_stop(idle_since=None, now=10**9, limit=LIMIT)
