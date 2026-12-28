"""Decide distribution from an event or a single observation of the requested source."""

from dataclasses import dataclass
from enum import Enum
import re
from typing import Optional, Union


LABEL = "installable"


@dataclass(frozen=True)
class Publication:
    sha: str
    pull_request: Optional[int]

    @property
    def channel(self):
        return f"pr-{self.pull_request}" if self.pull_request else "main"


def _validate_pr_number(number):
    if type(number) is not int or number < 1:
        raise ValueError("Invalid pull request number")


@dataclass(frozen=True)
class Retirement:
    pull_request: int

    def __post_init__(self):
        _validate_pr_number(self.pull_request)

    @property
    def channel(self):
        return f"pr-{self.pull_request}"


Plan = Optional[Union[Publication, Retirement]]


def eligible(pr: dict, repository: str) -> bool:
    return (
        pr["state"] == "open"
        and pr["head"]["repo"] is not None
        and pr["head"]["repo"]["full_name"] == repository
        and pr["base"]["repo"]["full_name"] == repository
        and any(label["name"] == LABEL for label in pr["labels"])
    )


@dataclass(frozen=True)
class ManualPullRequest:
    """A dispatch names the PR. The controller SHA is never its source."""

    number: int

    def plan(self, repository, pr) -> Publication:
        if not eligible(pr, repository):
            raise ValueError(
                "Manual PR publication requires an open same-repository PR labeled installable"
            )
        return pr_publication(self.number, pr)


def select_request(
    event_name: str, event: dict, repository: str, ref: str, sha: str
) -> Union[Plan, ManualPullRequest]:
    number = _manual_pr_number(event_name, event)
    if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository):
        raise ValueError("Invalid GitHub repository")
    if event["repository"]["full_name"] != repository:
        return None
    if event_name in ("push", "workflow_dispatch"):
        if ref != "refs/heads/main" or event.get("deleted") is True:
            return None
        revision = event["after"] if event_name == "push" else sha
        if not re.fullmatch(r"[0-9a-f]{40}", revision):
            raise ValueError("Invalid main commit SHA")
        if number is not None:
            return ManualPullRequest(number)
        return Publication(revision, None)
    if event_name != "pull_request_target":
        return None
    if event["action"] not in (
        "opened",
        "reopened",
        "synchronize",
        "labeled",
        "unlabeled",
        "closed",
    ):
        return None
    pr = event["pull_request"]
    if pr["head"]["repo"] is None or pr["head"]["repo"]["full_name"] != repository:
        return None
    number = event["number"]
    # Check the PR's full label set even when another label caused the event.
    if not eligible(pr, repository):
        return Retirement(number)
    return pr_publication(number, pr)


def pr_publication(number, pr):
    _validate_pr_number(number)
    revision = pr["head"]["sha"]
    if not re.fullmatch(r"[0-9a-f]{40}", revision):
        raise ValueError("Invalid pull request commit SHA")
    return Publication(revision, number)


def _manual_pr_number(event_name, event):
    number = (
        (event.get("inputs") or {}).get("pull_request", "")
        if event_name == "workflow_dispatch"
        else ""
    )
    if number == "":
        return None
    if not isinstance(number, str) or not re.fullmatch(r"[1-9][0-9]*", number):
        raise ValueError("Manual PR number must be a positive integer")
    return int(number)


def completion_plan(
    event_name, event, repository, ref, *, controller_sha, source_sha
) -> Plan:
    """Finish checks eligibility against the originally planned source."""
    request = select_request(event_name, event, repository, ref, controller_sha)
    if isinstance(request, ManualPullRequest):
        if not isinstance(source_sha, str) or not re.fullmatch(
            r"[0-9a-f]{40}", source_sha
        ):
            raise ValueError(
                "Manual PR completion requires the exact planned --source-sha"
            )
        return Publication(source_sha, request.number)
    if (
        isinstance(request, Publication)
        and source_sha is not None
        and source_sha != request.sha
    ):
        raise ValueError("Planned source SHA does not match the event")
    return request


def matches_source(plan: Publication, repository: str, observed: dict) -> bool:
    """Progress requires the planned source, even while mergeability is pending."""
    if plan.pull_request is None:
        return observed["object"]["sha"] == plan.sha
    return eligible(observed, repository) and observed["head"]["sha"] == plan.sha


class Decision(Enum):
    APPROVE = "approve"
    SKIP = "skip"
    WAIT = "wait"


def decide(
    plan: Union[Publication, Retirement], repository: str, observed: dict
) -> Decision:
    if isinstance(plan, Retirement):
        return Decision.SKIP if eligible(observed, repository) else Decision.APPROVE
    if plan.pull_request is None:
        head = observed["object"]["sha"]
        if not isinstance(head, str) or not re.fullmatch(r"[0-9a-f]{40}", head):
            raise ValueError("GitHub returned an invalid main commit SHA")
    if not matches_source(plan, repository, observed):
        return Decision.SKIP
    if plan.pull_request is None or observed["mergeable"] is True:
        return Decision.APPROVE
    if observed["mergeable"] is None:
        return Decision.WAIT
    if observed["mergeable"] is False:
        raise ValueError(
            f"PR #{plan.pull_request} has merge conflicts. Resolve the conflicts and push again."
        )
    raise ValueError("GitHub returned an invalid mergeability status")
