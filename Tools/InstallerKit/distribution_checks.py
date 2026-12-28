"""Read the selected revision and recheck a plan against current GitHub state."""

import re
import time
from typing import Optional

from Tools.InstallerKit.distribution_policy import (
    Decision,
    ManualPullRequest,
    Plan,
    decide,
    select_request,
)


def event_plan(event_name, event, repository, ref, sha, fetch) -> Plan:
    request = select_request(event_name, event, repository, ref, sha)
    if isinstance(request, ManualPullRequest):
        pr = fetch(f"repos/{repository}/pulls/{request.number}")
        return request.plan(repository, pr)
    return request


def observe(plan, repository, fetch):
    if plan.pull_request is None:
        return fetch(f"repos/{repository}/git/ref/heads/main")
    return fetch(f"repos/{repository}/pulls/{plan.pull_request}")


def approved_state(plan: Plan, repository: str, fetch) -> Optional[dict]:
    """Use the same response for permission and any release metadata."""
    if plan is None:
        return None
    # Mergeability is asynchronous. The PR may have changed during any wait.
    for delay in (0, 2, 4, 8, 16):
        if delay:
            time.sleep(delay)
        current = observe(plan, repository, fetch)
        decision = decide(plan, repository, current)
        if decision is Decision.APPROVE:
            return current
        if decision is Decision.SKIP:
            return None
    raise ValueError(
        f"GitHub has not finished checking merge conflicts for PR #{plan.pull_request}. Rerun this workflow."
    )


def source_available(
    directory: Optional[str], revision: str, repository: str, fetch
) -> bool:
    """A registered app may exist only on an installable branch before its first merge."""
    if directory is None:
        return True
    parts = directory.split("/")
    for index, name in enumerate(parts):
        tree = fetch(f"repos/{repository}/git/trees/{revision}")
        if tree.get("truncated") is not False or not isinstance(tree.get("tree"), list):
            raise ValueError("Could not determine app source availability")
        item = next((entry for entry in tree["tree"] if entry["path"] == name), None)
        if item is None:
            return False
        if item["type"] != "tree":
            raise ValueError("Registered app source must contain only directories")
        if index + 1 < len(parts):
            revision = item.get("sha", "")
            if not re.fullmatch(r"[0-9a-f]{40}", revision):
                raise ValueError("Missing app source tree revision")
    return True
