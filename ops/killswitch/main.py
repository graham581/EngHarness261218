"""Cloud Run function: disable billing on the project when spending reaches the cap.

Triggered by the budget's Pub/Sub topic. The decision lives in decision.py; this
file only does the Google Cloud calls. With DRY_RUN=true it disables nothing and
instead reports whether it has the permission it would need.

Environment: PROJECT_ID, CAP (e.g. 400), CAP_CURRENCY (e.g. AUD), DRY_RUN.
"""

import os
from typing import Any

import functions_framework
import google.auth
from google.auth.transport.requests import AuthorizedSession

from decision import over_cap, parse_message

UNLINK_PERMISSION = "resourcemanager.projects.deleteBillingAssignment"


def _session() -> AuthorizedSession:
    credentials, _ = google.auth.default(scopes=["https://www.googleapis.com/auth/cloud-platform"])
    return AuthorizedSession(credentials)


def _can_unlink_billing(session: AuthorizedSession, project: str) -> bool:
    response = session.post(
        f"https://cloudresourcemanager.googleapis.com/v3/projects/{project}:testIamPermissions",
        json={"permissions": [UNLINK_PERMISSION]},
    )
    response.raise_for_status()
    return UNLINK_PERMISSION in response.json().get("permissions", [])


def _disable_billing(session: AuthorizedSession, project: str) -> None:
    url = f"https://cloudbilling.googleapis.com/v1/projects/{project}/billingInfo"
    current = session.get(url)
    current.raise_for_status()
    if not current.json().get("billingEnabled"):
        print(f"kill switch: billing already disabled on {project}")
        return
    response = session.put(url, json={"billingAccountName": ""})
    response.raise_for_status()
    print(f"kill switch: BILLING DISABLED on {project}")


@functions_framework.cloud_event
def on_budget_message(event: Any) -> None:
    project = os.environ["PROJECT_ID"]
    cap = float(os.environ["CAP"])
    currency = os.environ["CAP_CURRENCY"]
    dry_run = os.environ.get("DRY_RUN", "false").lower() == "true"

    update = parse_message(event.data["message"])
    print(f"kill switch: {update.budget} at {update.cost:.2f} {update.currency}, cap {cap:.2f}")
    if not over_cap(update, cap, currency):
        return

    session = _session()
    if dry_run:
        permission = "OK" if _can_unlink_billing(session, project) else "MISSING"
        print(f"kill switch: DRY RUN, would disable billing; permission {permission}")
        return
    _disable_billing(session, project)
