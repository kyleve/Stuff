"""Identify the native test selection from the jobs and their coverage record."""

from functools import cache
import json
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory

from Tools.circleci_pipeline import uuid
from Tools.repository import repository_root


@cache
def _config():
    path = repository_root(__file__) / "Tools/CI/ci-validation-jobs.json"
    return json.loads(path.read_text())["circleci"]


def _coverage(verifier):
    with TemporaryDirectory() as directory:
        command = repository_root(__file__) / "circleci-artifacts"
        subprocess.check_output(
            [str(command), "--output", directory, verifier], timeout=90
        )
        path = Path(directory) / "comparison/coverage.json"
        if path.parent.is_symlink() or path.is_symlink() or not path.is_file():
            return {}
        return json.loads(path.read_text())


def _consistent_coverage(record):
    event = record["event"]
    if type(event["version"]) is not int:
        return False
    if event["version"] in (1, 2):
        # Older verified controls did not carry ownership findings. Read
        # them only for historical cost attribution, never to authorize CI.
        return True
    if event["version"] != 3:
        return False
    setup = event["setup"]
    full = record["requested"] == "full"
    if (
        event["provider"] != "circleci"
        or not re.fullmatch(r"[0-9]+\.[0-9]+", event["xcode"])
        or not re.fullmatch(r"[0-9]+\.[0-9]+", event["runtime"])
        or uuid(setup["job"]) in record["jobs"].values()
        or setup["result"] not in {"checked", "control", "unavailable"}
        or (setup["result"] != "checked" and event["scope"] != "full")
        or record["violation"] is not False
        or record["audit_violation"] is not (False if full else None)
        or not re.fullmatch(r"[0-9a-f]{64}", record["selection"])
    ):
        return False
    for field in ("units", "snapshots", "snapshot_suites"):
        count = record["inventory"][field]
        actual = record[field]
        if (
            type(count) is not int
            or actual != sorted(set(actual))
            or len(actual) > count
            or (full and len(actual) != count)
        ):
            return False
    bundles = {name.partition("/")[0] for name in record["snapshot_suites"]}
    return sorted(bundles) == record["snapshots"]


def _verified(run, workflow, trigger, jobs, names):
    if workflow["outcome"] != "succeeded" or any(
        job["outcome"] != "succeeded" for job in jobs.values()
    ):
        return "Unknown"
    roles = ("builder", "units", "snapshots", "verifier")
    ids = {role: uuid(jobs[name]["id"]) for role, name in zip(roles, names)}
    if len(set(ids.values())) != len(roles):
        return "Unknown"

    vcs = trigger["vcs"]
    expected = {
        "pipeline": run["id"],
        "workflow": workflow["id"],
        "event": trigger["type"],
        "head": vcs["revision"],
    }
    if trigger["type"] == "pull_request":
        [pr] = vcs["pull_requests"]
        expected.update(
            pr=str(pr["number"]),
            pr_head=vcs["revision"],
            repository=vcs["target_repository_url"].removeprefix("https://github.com/"),
        )
    else:
        # A manual gate has no GitHub PR identity, even on a PR branch.
        expected.update(scope="full", pr="", pr_head="")
    record = _coverage(ids["verifier"])
    if (
        record["jobs"] != ids
        or not _consistent_coverage(record)
        or any(record["event"][key] != value for key, value in expected.items())
    ):
        return "Unknown"
    # A candidate preview can still result in a full run under comparison policy.
    if record["requested"] == "full":
        return "Full"
    if (
        record["requested"] == "affected"
        and trigger["type"] == "pull_request"
        and record["event"]["scope"] == "candidate"
    ):
        return "Affected"
    return "Unknown"


def selection(run, workflow):
    """Keep ambiguous selections visible without guessing from cost or duration."""
    config = _config()
    try:
        trigger = run["references"]["event"]["attributes"]
        group = workflow["jobs"]
        jobs = {job["name"]: job for job in group["items"]}
        if (
            workflow["name"] != config["workflow"]
            or group["is_truncated"]
            or group["total_count"] != len(jobs)
            or len(group["items"]) != len(jobs)
        ):
            return "Unknown"
        names = config["jobs"]
        if trigger["type"] == "pull_request":
            if jobs.keys() in ({config["skipped_job"]}, {"Documentation only"}):
                return "Skipped"
            if jobs.keys() == {config["mr_review_job"]}:
                return "Mr Review"
            # Before the verifier, the shared builder always ran the full suite.
            legacy = set(names[:-1])
            if jobs.keys() in (legacy, legacy | {"Build Where Audiences"}):
                return "Full"
        elif trigger["type"] != "api":
            return "Unknown"
        if jobs.keys() == set(names):
            return _verified(run, workflow, trigger, jobs, names)
    except (AttributeError, KeyError, TypeError, ValueError):
        # Missing or stale workflow evidence should not hide billed work.
        # Transport errors still propagate so the audit preserves the last report.
        return "Unknown"
    return "Unknown"
