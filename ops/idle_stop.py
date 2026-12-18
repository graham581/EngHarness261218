"""Stop the eval VM once it has been idle for a while.

Run every few minutes by a systemd timer on the VM (see ops/vm/startup.sh).
Busy means an eval or kit command is running, a Docker container is up, or
someone is logged in. After IDLE_LIMIT_MINUTES of not being busy, the VM powers
off, which stops compute billing (the disk is still billed).

Runs on the VM's system Python, so it uses only the standard library.
"""

import os
import subprocess
import time
from dataclasses import dataclass
from pathlib import Path

STATE_FILE = Path("/run/idle-stop/idle_since")  # /run is cleared on every boot
EVAL_PATTERN = r"eval/run\.py|-m kit "


@dataclass(frozen=True)
class Activity:
    eval_running: bool
    containers: int
    logins: int


def is_busy(activity: Activity) -> bool:
    return activity.eval_running or activity.containers > 0 or activity.logins > 0


def next_idle_since(busy: bool, idle_since: float | None, now: float) -> float | None:
    """When the current quiet spell began, or None while busy."""
    if busy:
        return None
    return idle_since if idle_since is not None else now


def should_stop(idle_since: float | None, now: float, limit: float) -> bool:
    return idle_since is not None and now - idle_since >= limit


def _count_lines(command: list[str]) -> int:
    result = subprocess.run(command, capture_output=True, text=True, check=False)
    return len([line for line in result.stdout.splitlines() if line.strip()])


def current_activity() -> Activity:
    return Activity(
        eval_running=_count_lines(["pgrep", "-f", EVAL_PATTERN]) > 0,
        containers=_count_lines(["docker", "ps", "-q"]),
        logins=_count_lines(["who"]),
    )


def main() -> None:
    limit = float(os.environ.get("IDLE_LIMIT_MINUTES", "30")) * 60
    now = time.time()
    activity = current_activity()
    previous = float(STATE_FILE.read_text()) if STATE_FILE.exists() else None
    idle_since = next_idle_since(is_busy(activity), previous, now)

    STATE_FILE.parent.mkdir(parents=True, exist_ok=True)
    if idle_since is None:
        STATE_FILE.unlink(missing_ok=True)
    else:
        STATE_FILE.write_text(str(idle_since))

    idle_minutes = 0.0 if idle_since is None else (now - idle_since) / 60
    print(f"idle-stop: {activity}, idle for {idle_minutes:.0f} min")
    if should_stop(idle_since, now, limit):
        print("idle-stop: idle limit reached, powering off")
        subprocess.run(["systemctl", "poweroff"], check=False)


if __name__ == "__main__":
    main()
