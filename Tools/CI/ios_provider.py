"""Read public validation evidence. Never send credentials or log artifact URLs."""

from __future__ import annotations

from contextlib import contextmanager
from datetime import datetime
from http.client import HTTPException
import json
import signal
from urllib.request import build_opener

from Tools.CI import ios_scope, validation
from Tools.circleci_pipeline import ArtifactRedirects, artifact_url, uuid


PROJECT = "circleci/HfkN3cJ2hk23YfG42g3oS1/E7hn5FALiSX67sknpk9SZu"
API = "https://circleci.com/api/v2"
WORKFLOWS = {
    "push": "Main validation",
    "pull_request": "PR validation",
    "api": "Manual validation",
}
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


def setup_name(event):
    return "Plan iOS" if event == "pull_request" else "Prepare workflow"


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
    """Only the latest unambiguous result from our integration can qualify."""
    url = f"https://api.github.com/repos/kyleve/Stuff/commits/{revision}/check-runs"
    checks = []
    for page in range(1, 11):
        response = fetch(f"{url}?filter=all&per_page=100&page={page}")
        rows = response["check_runs"]
        checks.extend(
            row
            for row in rows
            if row["name"] == "Main validation - 5f599fdc" and row["app"]["id"] == 18001
        )
        if page * 100 >= response["total_count"]:
            if (page - 1) * 100 + len(rows) != response["total_count"]:
                raise ValueError("Main checks changed during discovery")
            break
    else:
        raise ValueError("Incomplete check history")
    latest = max(row["started_at"] for row in checks)
    [check] = [row for row in checks if row["started_at"] == latest]
    workflow = uuid(json.loads(check["external_id"])["workflow-id"])
    if (
        check["head_sha"] != revision
        or check["status"] != "completed"
        or check["conclusion"] != "success"
        or not isinstance(check["details_url"], str)
        or check["details_url"].partition("?")[0]
        != f"https://app.circleci.com/workflow/{workflow}"
    ):
        raise ValueError("No qualifying full check on the target")
    return workflow


def workflows(pipeline, event, workflow, fetch):
    """Never combine a rerun with its predecessor's artifacts or receipts."""
    items = list(validation.pages(f"{API}/pipeline/{uuid(pipeline)}/workflow", fetch))
    setup, current = setup_name(event), WORKFLOWS[event]
    if (
        len({item["name"] for item in items}) != len(items)
        or any(item["name"] not in {setup, current} for item in items)
        or any(
            w["pipeline_id"] != pipeline or w["project_slug"] != PROJECT for w in items
        )
    ):
        raise ValueError(
            "Expected one setup and one validation workflow in this pipeline"
        )
    by_name = {item["name"]: item for item in items}
    if current in by_name and by_name[current]["id"] != workflow:
        raise ValueError("Unexpected validation attempt")
    return by_name.get(setup), by_name.get(current)


def baseline(revision, fetch=validation.read):
    workflow = main_check(revision, fetch)
    pipeline = uuid(fetch(f"{API}/workflow/{workflow}")["pipeline_id"])
    origin = fetch(f"{API}/pipeline/{pipeline}")
    trigger = origin["trigger_parameters"]
    setup, current = workflows(pipeline, "push", workflow, fetch)
    if not (
        setup
        and current
        and origin["id"] == pipeline
        and origin["project_slug"] == PROJECT
        and trigger["circleci"]["event_type"] == "push"
        and trigger["git"]["branch"] == "main"
        and trigger["git"]["checkout_sha"] == revision
        and setup["status"] == current["status"] == "success"
    ):
        raise ValueError("Expected a successful main push at this revision")
    jobs = list(validation.jobs(workflow, fetch))
    ids = validation.job_ids(jobs, None, "push")
    [number] = [j["job_number"] for j in jobs if j["id"] == ids[validation.VERIFIER]]
    return {
        "revision": revision,
        "pipeline": pipeline,
        "workflow": workflow,
        "setupWorkflow": uuid(setup["id"]),
        "jobs": ids,
        "verifier": number,
    }


def timestamp(value):
    # Python 3.9 accepts only three or six fractional digits.
    pattern = "%Y-%m-%dT%H:%M:%S" + (".%f" if "." in value else "") + "%z"
    return datetime.strptime(value, pattern)


def measured(job):
    start = timestamp(job["started_at"])
    end = timestamp(job["stopped_at"]) if job["stopped_at"] else None
    return {
        "id": job["id"],
        "number": job["job_number"],
        "wall": (end - start).total_seconds() if end else None,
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
