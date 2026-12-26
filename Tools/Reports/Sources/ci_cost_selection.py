"""Identify the native test selection from the jobs and their coverage record."""

from dataclasses import dataclass
from functools import cache
import json
import re
from typing import Optional

from Tools.Shared.CircleCI.Sources.circleci_pipeline import uuid
from Tools.repository import repository_root
from Tools.Reports.Sources.ci_cost_records import REPOSITORY, circle_records


@cache
def jobs_config():
    path = repository_root(__file__) / "Tools/CI/ci-validation-jobs.json"
    return json.loads(path.read_text())


@dataclass(frozen=True)
class Native:
    mode: str
    # Coverage is only available with a matching setup job and v3 verifier.
    coverage: Optional[dict] = None

    @property
    def comparison(self):
        if self.coverage:
            event = self.coverage["event"]
            identity = tuple(
                event[key] for key in ("head", "tree", "policy", "xcode", "runtime")
            )
            inventory = tuple(
                self.coverage["inventory"][key]
                for key in ("units", "snapshots", "snapshot_suites")
            )
            return identity, inventory


UNKNOWN = Native("Unknown")


def _worker_counts_match(record):
    # A dropped name in a summary must not become an apparent saving. Check
    # against the counts the verifier retained for each actual worker.
    workers = record["coverage"]
    if not isinstance(workers, dict) or len(workers) < 2:
        return False
    snapshots = [workers[f"snapshots-{i}"] for i in range(len(workers) - 1)]
    for key, rows in (("units", [workers["units-0"]]), ("snapshot_suites", snapshots)):
        for worker in rows:
            full, actual, cases = worker["full"], worker["actual"], worker["cases"]
            if (
                not all(type(value) is int for value in (full, actual, cases))
                or not 0 <= actual <= full
                or cases < actual
                or (not actual and cases)
            ):
                return False
        if sum(row["full"] for row in rows) != record["inventory"][key]:
            return False
        if sum(row["actual"] for row in rows) != len(record[key]):
            return False
    return True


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
            or not isinstance(actual, list)
            or not all(isinstance(name, str) and name for name in actual)
            or actual != sorted(set(actual))
            or len(actual) > count
            or (full and len(actual) != count)
        ):
            return False
    bundles = {name.partition("/")[0] for name in record["snapshot_suites"]}
    return (
        # One worker can legitimately be empty. A completely empty affected
        # assignment is rejected by the builder and cannot prove avoidance.
        (full or bool(record["units"] or record["snapshots"]))
        and sorted(bundles) == record["snapshots"]
        and record["inventory"]["snapshots"] <= record["inventory"]["snapshot_suites"]
        and _worker_counts_match(record)
    )


def _verified(run, workflow, trigger, jobs, names, setup, base, read):
    if workflow["outcome"] != "succeeded" or any(
        job["outcome"] != "succeeded" for job in jobs.values()
    ):
        return UNKNOWN
    roles = ("builder", "units", "snapshots", "verifier")
    ids = {role: uuid(jobs[name]["id"]) for role, name in zip(roles, names)}
    if len(set(ids.values())) != len(roles):
        return UNKNOWN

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
    record = read(ids["verifier"], ("coverage.json",)).get("coverage.json", {})
    if (
        record["jobs"] != ids
        or not _consistent_coverage(record)
        or any(record["event"][key] != value for key, value in expected.items())
    ):
        return UNKNOWN
    event = record["event"]
    coverage = None
    if event["version"] == 3:
        if (
            event["setup"]["job"] != setup
            or event["repository"] != REPOSITORY
            or event["scope"] not in {"full", "candidate"}
            or (event["policy"] == "compare" and record["requested"] == "affected")
            or not re.fullmatch(r"[a-f0-9]{40}", event["tree"])
            or event["policy"] not in {"production", "test-only", "compare"}
        ):
            return UNKNOWN
        if trigger["type"] == "pull_request":
            if (
                event["setup"]["result"] == "control"
                or not re.fullmatch(r"[a-f0-9]{40}", base)
                or event["base"] != base
            ):
                return UNKNOWN
        elif event["setup"]["result"] != "control":
            return UNKNOWN
        coverage = record
    # A candidate preview can still result in a full run under comparison policy.
    if record["requested"] == "full":
        return Native("Full", coverage)
    if (
        record["requested"] == "affected"
        and trigger["type"] == "pull_request"
        and record["event"]["scope"] == "candidate"
    ):
        return Native("Affected", coverage)
    return UNKNOWN


def selection(run, workflow, setup=None, base=None, read=None):
    """Keep ambiguous selections visible without guessing from cost or duration."""
    config = jobs_config()["circleci"]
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
            return UNKNOWN
        names = config["jobs"]
        if trigger["type"] == "pull_request":
            if jobs.keys() in ({config["skipped_job"]}, {"Documentation only"}):
                return Native("Skipped")
            if jobs.keys() == {config["mr_review_job"]}:
                return Native("Mr Review")
            # Before the verifier, the shared builder always ran the full suite.
            legacy = set(names[:-1])
            if jobs.keys() in (legacy, legacy | {"Build Where Audiences"}):
                return Native("Full")
        elif trigger["type"] != "api":
            return UNKNOWN
        if jobs.keys() == set(names):
            return _verified(
                run, workflow, trigger, jobs, names, setup, base, read or circle_records
            )
    except (AttributeError, KeyError, TypeError, ValueError):
        # Missing or stale workflow evidence should not hide billed work.
        # Transport errors still propagate so the audit preserves the last report.
        return UNKNOWN
    return UNKNOWN
