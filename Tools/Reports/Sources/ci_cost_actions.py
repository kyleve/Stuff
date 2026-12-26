"""Read completed GitHub Actions workflow durations and attribute PR diagnostics by attempt."""

from collections import defaultdict
from dataclasses import dataclass
from datetime import date, datetime, time, timedelta, timezone
import json
import re
import subprocess
from typing import Optional
from urllib.parse import urlencode

from Tools.CI.Sources.ci_actions_evidence import attempt_jobs, attempt_url, succeeded
from Tools.Reports.Sources.ci_cost_records import (
    REPOSITORY,
    VIOLATIONS,
    decision,
    github_records,
)
from Tools.Reports.Sources.ci_cost_selection import jobs_config


def page(start, end, number):
    query = urlencode(
        {
            "created": f"{start:%Y-%m-%dT%H:%M:%SZ}..{end - timedelta(seconds=1):%Y-%m-%dT%H:%M:%SZ}",
            "exclude_pull_requests": "true",
            "per_page": 100,
            "page": number,
        }
    )
    return json.loads(
        subprocess.check_output(
            ["gh", "api", f"repos/{{owner}}/{{repo}}/actions/runs?{query}"],
            timeout=90,
        )
    )


def runs(start, end):
    response = page(start, end, 1)
    count = response["total_count"]
    if type(count) is not int or count < 0:
        raise ValueError("Invalid GitHub Actions run count")
    # GitHub caps filtered searches at 1,000 results, even with pagination.
    # Split into disjoint whole-second intervals, including on a busy day.
    if count >= 1000:
        seconds = (end - start) // timedelta(seconds=1)
        if seconds < 2:
            raise ValueError("Too many GitHub runs in a single second")
        middle = start + timedelta(seconds=seconds // 2)
        left = yield from runs(start, middle)
        right = yield from runs(middle, end)
        if left + right < count:
            raise ValueError("GitHub Actions history is incomplete after splitting")
        return left + right
    for offset in range(0, max(count, 1), 100):
        if offset:
            response = page(start, end, offset // 100 + 1)
        items = response["workflow_runs"]
        if response["total_count"] != count or len(items) != min(100, count - offset):
            raise ValueError("GitHub Actions history changed or a page is incomplete")
        yield from items
    return count


def attempts(run):
    # The list endpoint only gives timing for the latest attempt of each run.
    number = run["run_attempt"]
    if type(number) is not int or number < 1:
        raise ValueError("Invalid GitHub Actions attempt")
    yield run
    for previous in range(1, number):
        path = f"repos/{{owner}}/{{repo}}/actions/runs/{run['id']}/attempts/{previous}"
        attempt = json.loads(subprocess.check_output(["gh", "api", path], timeout=90))
        if attempt["id"] != run["id"] or attempt["run_attempt"] != previous:
            raise ValueError("Unexpected GitHub Actions attempt")
        yield attempt


def workflows(start, end, observations=None):
    """Measure each attempt in the original run's UTC creation week."""
    seen = set()
    completed = []
    for run in runs(
        datetime.combine(start, time.min, timezone.utc),
        datetime.combine(end, time.min, timezone.utc),
    ):
        identifier = run["id"]
        if type(identifier) is not int or identifier in seen:
            raise ValueError("Invalid or duplicate GitHub Actions run ID")
        seen.add(identifier)
        name = run["name"]
        fmt = "%Y-%m-%dT%H:%M:%SZ"
        created = datetime.strptime(run["created_at"], fmt)
        if (
            not isinstance(name, str)
            or not name.strip()
            or not start <= created.date() < end
        ):
            raise ValueError(f"Invalid GitHub Actions run {identifier}")
        for attempt in attempts(run):
            # GitHub can retain a queued run for weeks. Do not charge it zero
            # seconds or treat all the time since submission as execution.
            if attempt["status"] != "completed":
                yield created.date(), name, None
                continue
            started = datetime.strptime(attempt["run_started_at"], fmt)
            stopped = datetime.strptime(attempt["updated_at"], fmt)
            if not created <= started <= stopped:
                raise ValueError(f"Invalid GitHub Actions timing for {identifier}")
            seconds = int((stopped - started).total_seconds())
            if (
                observations is not None
                and attempt.get("event") == "pull_request"
                and attempt.get("path") == ".github/workflows/ci.yml"
            ):
                completed.append((attempt, created.date(), seconds))
            yield created.date(), name, seconds
    if completed:
        artifacts = _artifacts({run["run_attempt"] for run, _, _ in completed})
        for run, day, seconds in completed:
            observations.append(_observe(day, seconds, run, artifacts))


@dataclass(frozen=True)
class Attempt:
    day: date
    seconds: int
    run: int
    attempt: int
    url: str
    decisions: tuple = ()
    complete: bool = False
    web: Optional[dict] = None


def _api(path):
    return json.loads(
        subprocess.check_output(["gh", "api", f"repos/{REPOSITORY}/{path}"], timeout=60)
    )


def _artifacts(attempts):
    # GitHub can retain hundreds of historical CI runs with no diagnostics.
    # List by exact artifact name first, then fetch jobs only for candidates.
    results = defaultdict(list)
    for attempt in sorted(attempts):
        for group in ("classification", "ownership", "web-verification"):
            name = f"{group}-{attempt}"
            seen = set()
            for number in range(1, 101):
                page = _api(f"actions/artifacts?name={name}&per_page=100&page={number}")
                items = page["artifacts"]
                for item in items:
                    if item["id"] in seen or item["name"] != name:
                        raise ValueError("Ambiguous GitHub artifact listing")
                    seen.add(item["id"])
                    owner = item.get("workflow_run") or {}
                    results[owner.get("id"), attempt, group].append(item)
                if len(seen) == page["total_count"]:
                    break
                if len(items) != 100:
                    raise ValueError("Incomplete GitHub artifact listing")
            else:
                raise ValueError("Too many GitHub artifacts")
    return results


def _marker(steps, pattern):
    [marker] = [
        match.groups()
        for step in steps
        if (match := re.fullmatch(pattern, step["name"]))
    ]
    return marker


def _observe(day, seconds, run, artifacts):
    number, attempt = run["id"], run["run_attempt"]
    unknown = Attempt(
        day,
        seconds,
        number,
        attempt,
        f"https://github.com/{REPOSITORY}/actions/runs/{number}/attempts/{attempt}",
    )

    def read(group, *files):
        matches = artifacts.get((number, attempt, group), ())
        if (
            len(matches) != 1
            or matches[0]["workflow_run"]["head_sha"] != run["head_sha"]
        ):
            return {}
        return github_records(matches[0], files)

    try:
        if (
            run["repository"]["full_name"] != REPOSITORY
            or not re.fullmatch("[a-f0-9]{40}", run["head_sha"])
            or not any(
                (number, attempt, group) in artifacts
                for group in ("classification", "ownership", "web-verification")
            )
        ):
            return unknown
        config = jobs_config()["github_actions"]
        jobs = attempt_jobs(_api, run, config)
        if not jobs:
            return unknown
        classifier = jobs[config["classifier"]]
        steps = classifier["steps"]
        pr, tree = _marker(
            steps, r"Check agent guidance for PR #([1-9][0-9]*) on tree ([0-9a-f]{40})"
        )
        [base] = _marker(steps, r"PR base ([0-9a-f]{40})")
        [checkout] = _marker(steps, r"PR checkout ([0-9a-f]{40})")
        if run.get("pull_requests") and not any(
            item["number"] == int(pr) for item in run["pull_requests"]
        ):
            return unknown
        url = attempt_url(run)
        identity = dict(
            provider="github",
            repository=REPOSITORY,
            head=run["head_sha"],
            base=base,
            checkout=checkout,
            pr=pr,
            run=str(number),
            attempt=str(attempt),
        )
        data = read("classification", "classification.json")
        classification = decision(
            data.get("classification.json"),
            dict(identity, job="changes"),
            {"classification"},
            url,
        )
        if classification:
            labels = [
                step["name"]
                for step in steps
                if step["name"].startswith(config["selection_step"])
            ]
            # An unsafe model fails classification before any outputs are
            # emitted. Its skipped verification label has no scope suffix.
            if [name.rstrip() for name in labels] == [config["selection_step"]]:
                selectors = [
                    step["conclusion"]
                    for step in steps
                    if step["name"] == "Select validation for this checkout"
                ]
                if (
                    classifier["conclusion"] != "failure"
                    or selectors != ["failure"]
                    or classification.reason not in VIOLATIONS | {"unavailable_models"}
                ):
                    classification = None
            elif labels != [f"{config['selection_step']} {classification.scope}"]:
                classification = None
        records = [classification]
        host = jobs[config["job_names"]["test-macos"]]
        if host["conclusion"] != "skipped":
            data = read("ownership", "preview.json", "inventory.json")
            owner = dict(identity, job="test-macos")
            preview = decision(data.get("preview.json"), owner, {"preview"}, url)
            records.append(preview)
            if (
                not classification
                or classification.scope == "full"
                or not succeeded(classifier)
                or not preview
                or preview.reason == "unavailable_evidence"
                or "inventory.json" in data
            ):
                records.append(
                    decision(data.get("inventory.json"), owner, {"inventory"}, url)
                )
        elif classification and classification.scope in {"full", "review", "native"}:
            records.append(None)
        web = None
        if succeeded(jobs[config["job_names"]["test-web"]]):
            proof = read("web-verification", "verification.json").get(
                "verification.json"
            )
            if (
                proof
                and proof.get("verified") is True
                and proof.get("tree") == tree
                and proof.get("revision") == run["head_sha"]
                and proof.get("pr") == pr
                and proof.get("base") == base
                and proof.get("run") == str(number)
                and proof.get("attempt") == str(attempt)
            ):
                web = proof
        return Attempt(
            day,
            seconds,
            number,
            attempt,
            url,
            tuple(filter(None, records)),
            all(records),
            web,
        )
    except (AttributeError, KeyError, TypeError, ValueError):
        return unknown
