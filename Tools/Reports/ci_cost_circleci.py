"""Read complete CircleCI Insights workflow runs for the weekly cost audit."""

from dataclasses import dataclass
from datetime import date, datetime, timezone
import json
import re
import subprocess
from typing import Optional
from urllib.parse import quote, urlencode

from Tools.circleci_pipeline import uuid


NATIVE = "iOS CI"
FULL = "PR validation"
PLANNER = "Plan iOS"
PREPARE = "Prepare workflow"
UPPER = "Upper lint"
VALIDATION_EVENTS = {
    FULL: {"pull_request"},
    PLANNER: {"pull_request", "push"},
    UPPER: {"pull_request"},
    "Main validation": {"push"},  # Full validation before the daily policy.
    "Selected main validation": {"push"},
    "Full main validation": {"push", "schedule"},
    "Manual validation": {"api"},
}
# A single reporting window can include all three layouts and a rollback.
HISTORICAL = {NATIVE, "Select workflows", "Web CI"}


def _api(path, *options):
    return json.loads(
        subprocess.check_output(["circleci", "api", path, *options], timeout=60)
    )


def _items(path, query):
    params = {"all-branches": "true", **query}
    seen = set()
    for _ in range(100):
        endpoint = f"{path}?{urlencode(params)}"
        page = _api(endpoint)
        if not isinstance(page["items"], list) or "next_page_token" not in page:
            raise ValueError("Incomplete CircleCI Insights page")
        yield from page["items"]
        token = page["next_page_token"]
        if token is None:
            return
        if not isinstance(token, str) or not token or token in seen:
            raise ValueError("Invalid or repeated CircleCI Insights page token")
        seen.add(token)
        params["page-token"] = token
    raise ValueError("Too many CircleCI Insights pages")


def _time(value):
    # A missing offset could silently place the run in the host's local week.
    if not re.search(r"(Z|[+-]\d{2}:?\d{2})\Z", value):
        raise ValueError("Expected a CircleCI timestamp with a UTC offset")
    fmt = "%Y-%m-%dT%H:%M:%S.%f%z" if "." in value else "%Y-%m-%dT%H:%M:%S%z"
    return datetime.strptime(value, fmt).astimezone(timezone.utc)


def _workflows(start, end, project, pipelines):
    """Yield (UTC creation date, workflow name, credits, status, ID) in [start, end)."""
    path = f"api/v2/insights/{project}/workflows"
    # Insights can list charges before the summary learns a new name.
    # Keep summary-only names too, to detect missing pipelines and old retries.
    names = set()
    for item in _items(path, {"reporting-window": "last-90-days"}):
        name = item["name"]
        if not isinstance(name, str) or not name.strip() or name in names:
            raise ValueError("Invalid or duplicate CircleCI workflow name")
        names.add(name)
    for pipeline in pipelines:
        for attempt in pipeline.attempts:
            name = attempt["name"]
            if not isinstance(name, str) or not name.strip():
                raise ValueError(f"Invalid workflow name for {pipeline.id}")
            names.add(name)

    has_validation = False
    seen = set()
    dates = {"start-date": f"{start}T00:00:00Z", "end-date": f"{end}T00:00:00Z"}
    for name in sorted(names):
        for run in _items(f"{path}/{quote(name, safe='')}", dates):
            run_id = uuid(run["id"])
            created = _time(run["created_at"])
            credits, status = run["credits_used"], run["status"]
            if run_id in seen:
                raise ValueError(f"Repeated CircleCI workflow ID {run_id}")
            if (
                not start <= created.date() < end
                or _time(run["stopped_at"]) < created
                or type(credits) is not int
                or credits < 0
                or status
                not in ("success", "failed", "canceled", "error", "unauthorized")
            ):
                raise ValueError(f"Invalid CircleCI workflow run {run_id}")
            seen.add(run_id)
            has_validation |= name == NATIVE or name in VALIDATION_EVENTS
            yield created.date(), name, credits, status, run_id
    if not has_validation:
        raise ValueError("Missing CircleCI validation history")


def _pages(fetch):
    cursor = None
    seen = set()
    # Five busy weeks already span more than a hundred 20-item run pages.
    for _ in range(500):
        page = fetch(cursor)
        if not isinstance(page["data"], list):
            raise ValueError("Invalid CircleCI run search")
        yield from page["data"]
        pagination = page.get("page", {})
        if not isinstance(pagination, dict):
            raise ValueError("Invalid CircleCI pagination")
        cursor = pagination.get("next")
        if cursor is None:
            return
        if not isinstance(cursor, str) or not cursor or cursor in seen:
            raise ValueError("Invalid or repeated CircleCI run cursor")
        seen.add(cursor)
    raise ValueError("Too many CircleCI run search pages")


def _pipeline_workflows(pipeline, group):
    # Run search only embeds the first five workflows. A frequently retried
    # check can have more, and those retries contribute to the same check.
    items = group["items"]
    if group["is_truncated"]:

        def fetch(cursor):
            params = {"filter[run_id]": pipeline, "page[limit]": 20}
            if cursor:
                params["page[cursor]"] = cursor
            return _api(f"workflows?{urlencode(params)}")

        items = []
        for workflow in _pages(fetch):
            if workflow["references"]["run"]["id"] != pipeline:
                raise ValueError("CircleCI returned another pipeline's workflow")
            items.append({**workflow["attributes"], "id": workflow["id"]})
    if group["total_count"] != len(items):
        raise ValueError(f"Incomplete CircleCI workflows for {pipeline}")
    return items


@dataclass(frozen=True)
class Check:
    day: date
    number: int
    credits: int
    elapsed: float
    success: Optional[float]
    canceled: int = 0
    failed: int = 0


@dataclass(frozen=True)
class OutsideFull:
    """A separate charge or an event whose intended work is unknown."""

    day: date
    number: int
    kind: str
    credits: Optional[int]


@dataclass(frozen=True)
class _Pipeline:
    id: str
    event: dict
    started: datetime
    attempts: list


def _runs(scope):
    def search(cursor):
        query = {
            "scope": scope,
            "include": ["workflows"],
            "page": {"limit": 20},
        }
        if cursor:
            query["page"]["cursor"] = cursor
        return _api("runs/search", "--data", json.dumps(query))

    seen = set()
    start, end = _time(scope["from"]), _time(scope["to"])
    for run in _pages(search):
        pipeline = uuid(run["id"])
        event = run["references"]["event"]["attributes"]
        attrs = run["attributes"]
        started = _time(attrs["created_at"])
        if (
            run["references"]["project"]["id"] not in scope["project_ids"]
            or event["type"] not in ("pull_request", "push", "api", "schedule")
            or pipeline in seen
            or not start <= started < end
        ):
            raise ValueError(f"Unexpected CircleCI pipeline {pipeline}")
        seen.add(pipeline)
        if "workflows" not in attrs and attrs.get("current_outcome") == "not_run":
            attempts = []
        else:
            attempts = [
                item
                for item in _pipeline_workflows(pipeline, attrs["workflows"])
                if _time(item["created_at"]) < end
            ]
        yield _Pipeline(pipeline, event, started, attempts)


def _charges(attempts, prices):
    for item in attempts:
        key = uuid(item["id"])
        price = prices.pop(key, None)
        if price is None or price[0] != item["name"]:
            raise ValueError(f"Missing or duplicate CircleCI charge for {key}")
        if _time(item["ended_at"]) < _time(item["created_at"]):
            raise ValueError(f"CircleCI workflow {key} finished before it was created")
        yield item, price[1], price[2]


def _first_success(charges, started):
    required = {item["name"] for item, _, _ in charges}
    if PLANNER in required:
        required.add(FULL)
    elif FULL not in required:
        required.add(NATIVE)
    # A web retry may supersede a previous green job while native is still
    # running. Count only a set that was simultaneously successful.
    events = []
    for workflow, _, status in charges:
        begin = _time(workflow["created_at"])
        stop = _time(workflow["ended_at"])
        name = workflow["name"]
        events.append((begin, False, name, begin, status))
        events.append((stop, True, name, begin, status))
    current = {}
    passed = set()
    for time, finished, name, begin, status in sorted(events):
        if not finished:
            # A new setup attempt cannot inherit an earlier continuation,
            # including one that is still finishing.
            if name == PLANNER and current.get(FULL) != begin:
                passed.discard(FULL)
                current.pop(FULL, None)
            current[name] = begin
            passed.discard(name)
        elif current.get(name) == begin and status == "success":
            passed.add(name)
            if required <= passed:
                return (time - started).total_seconds()
    return None


def _check(started, number, charges):
    elapsed = []
    canceled = failed = total = 0
    for item, credits, status in charges:
        total += credits
        seconds = (_time(item["ended_at"]) - started).total_seconds()
        if seconds < 0:
            raise ValueError("CircleCI workflow finished before its pipeline started")
        elapsed.append(seconds)
        if status == "canceled":
            canceled += credits
        elif status != "success":
            failed += credits
    return Check(
        started.date(),
        number,
        total,
        max(elapsed),
        _first_success(charges, started),
        canceled,
        failed,
    )


def _previous_trigger(start, key, name):
    # A continuation or retry can cross the weekly cutoff. A missing pipeline
    # from this window is a reporting error, even for a renamed workflow.
    pipeline = uuid(_api(f"api/v2/workflow/{key}")["pipeline_id"])
    owner = _api(f"api/v2/pipeline/{pipeline}")
    if owner["id"] != pipeline or _time(owner["created_at"]).date() >= start:
        raise ValueError(f"Missing pipeline attempt for {name} charge {key}")
    if name not in VALIDATION_EVENTS and name != PREPARE:
        return None
    values = _api(f"api/v2/pipeline/{pipeline}/values")
    if values["pipeline.id"] != pipeline:
        raise ValueError(f"Wrong pipeline for {name} charge {key}")
    return values["pipeline.event.name"]


def collect(start, end, project):
    """Read one pipeline inventory for both total charges and PR attribution."""
    if start >= end:
        raise ValueError("Expected a nonempty CircleCI date range")
    project_id = uuid(_api(f"api/v2/project/{project}")["id"])
    scope = {
        "project_ids": [project_id],
        "from": f"{start}T00:00:00Z",
        "to": f"{end}T00:00:00Z",
    }
    pipelines = list(_runs(scope))
    workflows = list(_workflows(start, end, project, pipelines))
    # Reconcile the original names first. The same planner can belong to a PR
    # or a push, and full main runs can belong to a push or the daily schedule.
    checks = list(_pr_checks(pipelines, workflows))
    triggers = {
        uuid(item["id"]): run.event["type"]
        for run in pipelines
        for item in run.attempts
    }
    named = []
    for day, name, cost, status, key in workflows:
        event = (
            triggers[key] if key in triggers else _previous_trigger(start, key, name)
        )
        allowed = VALIDATION_EVENTS.get(name)
        if allowed and event not in allowed:
            raise ValueError(f"{name} reported for {event}")
        if name == PREPARE or (allowed and len(allowed) > 1):
            name = f"{name} ({event})"
        named.append((day, name, cost, status, key))
    return named, checks


def _pr_checks(pipelines, workflows):
    prices = {}
    for _, name, amount, status, key in workflows:
        if key in prices:
            raise ValueError(f"Duplicate CircleCI charge for {key}")
        prices[key] = (name, amount, status)
    # Historical controls were also used for main and manual requests.
    # Reconcile those attempts too. Otherwise a missing control
    # looks just like a successful trial after cutover.
    for run in pipelines:
        event, started = run.event, run.started
        charges = list(_charges(run.attempts, prices))
        names = {item["name"] for item, _, _ in charges}
        if event["type"] != "pull_request":
            continue
        [pr] = event["vcs"]["pull_requests"]
        number = pr["number"]
        if type(number) is not int or number < 1:
            raise ValueError(f"Invalid PR for pipeline {run.id}")
        unknown = names - HISTORICAL - {FULL, UPPER, PLANNER, PREPARE}
        upper = bool(names & {UPPER, PREPARE})
        if (
            unknown
            or (upper and names - {UPPER, PREPARE})
            or (PLANNER in names and names - {PLANNER, FULL})
        ):
            raise ValueError(f"Unexpected PR workflows for {run.id}: {sorted(names)}")
        if not charges:
            # Run search gives a PR number but no historical title or base.
            yield OutsideFull(started.date(), number, "No workflow evidence", None)
        elif upper:
            yield OutsideFull(
                started.date(), number, UPPER, sum(c for _, c, _ in charges)
            )
        else:
            if FULL in names and NATIVE in names:
                # Only the control was required during the side-by-side run.
                trial = sum(c for item, c, _ in charges if item["name"] == FULL)
                yield OutsideFull(started.date(), number, "Comparison", trial)
                charges = [c for c in charges if c[0]["name"] != FULL]
            elif FULL in names and names - {PLANNER, FULL}:
                raise ValueError(f"Missing comparison control for {run.id}")
            yield _check(started, number, charges)
