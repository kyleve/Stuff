"""Read public validation evidence. Never send credentials or log artifact URLs."""

from __future__ import annotations

from contextlib import contextmanager
from datetime import datetime
from http.client import HTTPException
import json
import re
import signal
from urllib.parse import quote
from urllib.request import build_opener

from Tools.CI import ios_scope, validation
from Tools.circleci_pipeline import ArtifactRedirects, artifact_url, uuid, workflow_pair


PROJECT = "circleci/HfkN3cJ2hk23YfG42g3oS1/E7hn5FALiSX67sknpk9SZu"
API = "https://circleci.com/api/v2"
FULL_MAIN = "Full main validation"
UNAVAILABLE = (
    HTTPException,
    OSError,
    ValueError,
    TypeError,
    KeyError,
    AttributeError,
    OverflowError,
)


@contextmanager
def lookup_budget(seconds):
    """Limit a whole sequence of optional reads in the planner or verifier."""

    def expired(*_):
        raise TimeoutError("Provider lookup timed out")

    previous = signal.signal(signal.SIGALRM, expired)
    signal.alarm(seconds)
    try:
        yield
    finally:
        signal.alarm(0)
        signal.signal(signal.SIGALRM, previous)


def artifacts(number, *paths):
    if type(number) is not int or number <= 0:
        raise ValueError("Invalid CircleCI job number")
    url = f"{API}/project/{PROJECT}/{number}/artifacts"
    rows = list(validation.pages(url))
    opener = build_opener(ArtifactRedirects)
    for path in paths:
        matches = [row for row in rows if row["path"] == path]
        if not matches:
            return
        [item] = matches
        with opener.open(artifact_url(item["url"]), timeout=10) as response:
            yield json.loads(response.read(8 * 1024 * 1024))


def main_check(revision, fetch):
    """Only the latest full main result can cover an unchanged day."""
    url = f"https://api.github.com/repos/kyleve/Stuff/commits/{revision}/check-runs"
    name = f"{FULL_MAIN} - 5f599fdc"
    # Audience builds keep adding checks even when the tip never changes.
    url += f"?check_name={quote(name)}&filter=all&per_page=100"
    checks = {}
    total = None
    for page in range(1, 11):
        response = fetch(f"{url}&page={page}")
        rows = response["check_runs"]
        if total is None:
            total = response["total_count"]
        if response["total_count"] != total or len(rows) != min(
            100, total - len(checks)
        ):
            raise ValueError("Main checks changed during discovery")
        for row in rows:
            if row["id"] in checks:
                raise ValueError("Duplicate main check")
            checks[row["id"]] = row
        if len(checks) == total:
            break
    else:
        raise ValueError("Incomplete check history")
    candidates = [
        (timestamp(row["started_at"]), row)
        for row in checks.values()
        if row["name"] == name and row["app"]["id"] == 18001
    ]
    latest = max(start for start, _ in candidates)
    [check] = [row for start, row in candidates if start == latest]
    workflow = uuid(json.loads(check["external_id"])["workflow-id"])
    if (
        check["head_sha"] != revision
        or check["status"] != "completed"
        or check["conclusion"] != "success"
        or not isinstance(check["details_url"], str)
        or check["details_url"].partition("?")[0]
        != f"https://app.circleci.com/workflow/{workflow}"
    ):
        raise ValueError("No qualifying full check on main")
    return workflow


def workflows(pipeline, event, workflow, fetch, *, mode):
    """Never combine a rerun with its predecessor's artifacts or receipts."""
    items = list(validation.pages(f"{API}/pipeline/{uuid(pipeline)}/workflow", fetch))
    setup, current, sibling = {
        "pull_request": ("Plan iOS", "PR validation", None),
        "push": (
            "Plan iOS",
            FULL_MAIN if mode == "full" else "Selected main validation",
            None,
        ),
        "schedule": ("Prepare workflow", FULL_MAIN, "Daily Where Audiences"),
        "api": ("Prepare workflow", "Manual validation", None),
    }[event]
    by_name = workflow_pair(
        items,
        project=PROJECT,
        pipeline=pipeline,
        setup=setup,
        delivery=current,
        sibling=sibling,
    )
    if current in by_name and by_name[current]["id"] != workflow:
        raise ValueError("Unexpected validation attempt")
    return by_name.get(setup), by_name.get(current)


def main_values(pipeline, fetch):
    # Scheduled pipelines omit the webhook's event_type. The values used to
    # compile the config identify both triggers and the two revisions.
    values = fetch(f"{API}/pipeline/{uuid(pipeline)}/values")
    if not (
        values["pipeline.id"] == pipeline
        and values["pipeline.project.slug"] == PROJECT
        and values["pipeline.event.name"] in ("push", "schedule")
        and values["pipeline.git.repo_url"] == "https://github.com/kyleve/Stuff"
        and values["pipeline.git.branch"] == "main"
        and values["pipeline.config.repository.name"] == "kyleve/Stuff"
        and values["pipeline.config.ref"] == "refs/heads/main"
        and values["pipeline.config.file_path"] == ".circleci/config.yml"
        and values["pipeline.config.sha"] == values["pipeline.git.revision"]
        and re.fullmatch("[0-9a-f]{40}", values["pipeline.git.revision"])
    ):
        raise ValueError(
            "Expected configuration and checkout at the same main revision"
        )
    return values


def full_run(workflow, fetch=validation.read):
    """Verify a full push or daily result, independent of optional timings."""
    pipeline = uuid(fetch(f"{API}/workflow/{uuid(workflow)}")["pipeline_id"])
    values = main_values(pipeline, fetch)
    event = values["pipeline.event.name"]
    setup, current = workflows(pipeline, event, workflow, fetch, mode="full")
    if not (setup and current and setup["status"] == current["status"] == "success"):
        raise ValueError("Expected a successful full main run")
    jobs = list(validation.jobs(workflow, fetch))
    ids = validation.job_ids(jobs, None, event)
    [number] = [j["job_number"] for j in jobs if j["id"] == ids[validation.VERIFIER]]
    return {
        "revision": values["pipeline.git.revision"],
        "event": event,
        "pipeline": pipeline,
        "workflow": workflow,
        "setupWorkflow": uuid(setup["id"]),
        "jobs": ids,
        "verifier": number,
    }


def recent_full_runs(fetch=validation.read):
    """Insights can lag. Use it only to find a bounded set of timing candidates."""
    url = f"{API}/insights/{PROJECT}/workflows/{quote(FULL_MAIN)}?branch=main"
    rows = sorted(
        fetch(url)["items"], key=lambda row: timestamp(row["created_at"]), reverse=True
    )
    return [uuid(row["id"]) for row in rows if row["status"] == "success"][:6]


def timestamp(value):
    # Python 3.9 accepts only three or six fractional digits.
    pattern = "%Y-%m-%dT%H:%M:%S" + (".%f" if "." in value else "") + "%z"
    return datetime.strptime(value, pattern)


def measured(job):
    # The verifier writes this report while running. CircleCI omits its
    # stopped_at field, so only completed jobs have a measured duration.
    wall = None
    if job["status"] != "running":
        wall = (
            timestamp(job["stopped_at"]) - timestamp(job["started_at"])
        ).total_seconds()
    return {
        "id": job["id"],
        "number": job["job_number"],
        "wall": wall,
    }


def planner_start(request):
    """Queue time adds to the PR wait, but does not use a Mac."""
    pipeline = validation.read(f"{API}/pipeline/{uuid(request['pipeline'])}")
    [job] = validation.jobs(request["setupWorkflow"])
    if job["id"] != request["setupJob"] or pipeline["id"] != request["pipeline"]:
        raise ValueError("Wrong planning attempt")
    start = timestamp(job["started_at"])
    return start, (start - timestamp(pipeline["created_at"])).total_seconds()


def durations(items, ids, layout, fetch=validation.read):
    """Get actual allocation and transfer clocks, including empty workers."""
    by_id = {j["id"]: j for j in items}
    records = {name: measured(by_id[key]) for name, key in ids.items()}

    # Keep the reads on the main thread. A timed-out thread pool still waits
    # for its pending reads at shutdown, delaying the required revision check.
    roles = ios_scope.roles(layout)
    for name, row in records.items():
        if name == validation.VERIFIER:
            continue
        number = row["number"]
        detail = fetch(f"{API}/project/{PROJECT}/job/{number}")
        row["class"] = detail["executor"]["resource_class"]
        if name not in roles or layout == "serial":
            row["transfers"] = []
            continue
        job = fetch(f"https://circleci.com/api/v1.1/project/{PROJECT}/{number}")
        label = (
            "Persisting to workspace"
            if name == "build-ios-tests"
            else "Attaching workspace"
        )
        actions = [
            a for step in job["steps"] for a in step["actions"] if a["name"] == label
        ]
        if not actions or sorted(a["index"] for a in actions) != list(
            range(len(actions))
        ):
            raise ValueError("Incomplete workspace timing")
        row["transfers"] = [
            a["run_time_millis"] / 1000
            for a in sorted(actions, key=lambda a: a["index"])
        ]

    return records
