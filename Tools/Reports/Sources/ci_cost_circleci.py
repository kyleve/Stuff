"""Read complete CircleCI Insights workflow runs for the weekly cost audit."""

from collections import defaultdict
from dataclasses import dataclass, replace
from datetime import date, datetime, timezone
from functools import cache
import json
import re
from statistics import median
import subprocess
from typing import Optional
from urllib.parse import quote, urlencode

from Tools.Shared.CircleCI.Sources.circleci_pipeline import uuid
from Tools.Reports.Sources import ci_cost_web
from Tools.Reports.Sources.ci_cost_records import REPOSITORY, circle_records, decision
from Tools.Reports.Sources.ci_cost_selection import Native, jobs_config, selection


SETUP = "Select workflows"
NATIVE = "iOS CI"
LEGACY = {SETUP, NATIVE}
PR_WORKFLOWS = LEGACY | {ci_cost_web.WORKFLOW}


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


def workflows(start, end, project):
    """Yield (UTC creation date, workflow name, credits, status, ID) in [start, end)."""
    if start >= end:
        raise ValueError("Expected a nonempty CircleCI date range")
    path = f"api/v2/insights/{project}/workflows"
    # The summary window moves with the query date. Use it only to discover
    # names, including workflows that ran before a rename or removal.
    names = set()
    for item in _items(path, {"reporting-window": "last-90-days"}):
        name = item["name"]
        if not isinstance(name, str) or not name.strip() or name in names:
            raise ValueError("Invalid or duplicate CircleCI workflow name")
        names.add(name)

    required = set(LEGACY)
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
            required.discard(name)
            yield created.date(), name, credits, status, run_id
    if required:
        raise ValueError(f"Missing CircleCI workflow history for {sorted(required)}")


def _pages(fetch):
    cursor = None
    seen = set()
    for _ in range(100):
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


def _workflow_jobs(pipeline, workflow):
    # The paged workflows endpoint omits the job list returned by run search.
    # Only use jobs explicitly attached to both this run and this workflow.
    def fetch(cursor):
        params = {"filter[workflow_id]": workflow, "page[limit]": 20}
        if cursor:
            params["page[cursor]"] = cursor
        return _api(f"jobs?{urlencode(params)}")

    items = []
    for job in _pages(fetch):
        refs = job["references"]
        if refs["workflow"]["id"] != workflow or refs["run"]["id"] != pipeline:
            raise ValueError("CircleCI returned another workflow's job")
        items.append({**job["attributes"], "id": job["id"]})
    return {"items": items, "total_count": len(items), "is_truncated": False}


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
    selection: str
    canceled: int = 0
    failed: int = 0
    control: Optional[float] = None
    pipeline: str = ""
    revision: str = ""
    decisions: tuple = ()
    complete: bool = False
    native: Optional[Native] = None
    web: Optional[ci_cost_web.Web] = None
    web_credits: int = 0

    @property
    def comparison(self):
        if self.native and self.native.comparison:
            return self.native.comparison, self.web.comparison if self.web else None


def _runs(scope, event_type):
    expression = f'pipeline.event.name == "{event_type}"'
    if event_type == "api":
        expression += ' and pipeline.parameters.manual_full_gate == "true"'

    def search(cursor):
        query = {
            "scope": scope,
            "filter": expression,
            "include": ["workflows.jobs"],
            "page": {"limit": 20},
        }
        if cursor:
            query["page"]["cursor"] = cursor
        return _api("runs/search", "--data", json.dumps(query))

    seen = set()
    for run in _pages(search):
        pipeline = uuid(run["id"])
        event = run["references"]["event"]["attributes"]
        attrs = run["attributes"]
        started = _time(attrs["created_at"])
        if (
            run["references"]["project"]["id"] not in scope["project_ids"]
            or event["type"] != event_type
            or pipeline in seen
            or not _time(scope["from"]) <= started < _time(scope["to"])
        ):
            raise ValueError(f"Unexpected CircleCI {event_type} pipeline {pipeline}")
        seen.add(pipeline)
        if attrs.get("current_outcome") == "not_run" and "workflows" not in attrs:
            continue
        yield run, event["vcs"], started


def _charges(run, prices, end):
    group = run["attributes"]["workflows"]
    for item in _pipeline_workflows(run["id"], group):
        if item["name"] not in PR_WORKFLOWS or _time(item["created_at"]).date() >= end:
            continue
        key = uuid(item["id"])
        price = prices.pop(key, None)
        if price is None or price[0] != item["name"]:
            raise ValueError(f"Missing or duplicate CircleCI charge for {key}")
        if group["is_truncated"] or item.get("jobs", {}).get("is_truncated"):
            item = {**item, "jobs": _workflow_jobs(run["id"], key)}
        yield item, price[1], price[2]


def _clean(charges, required):
    # A second setup or test attempt would make retries look like savings.
    return (
        len(charges) == len(required)
        and {item["name"] for item, _, status in charges if status == "success"}
        == required
    )


def _job(workflow, name):
    try:
        group = workflow["jobs"]
        if (
            group["is_truncated"] is not False
            or len(group["items"]) != group["total_count"]
        ):
            return None
        [job] = [j for j in group["items"] if j["name"] == name]
        return uuid(job["id"])
    except (KeyError, TypeError, ValueError):
        return None


def _identity(pipeline, revision, number):
    # Run search carries the PR and SHA, but only the pinned pipeline values
    # identify the base against which this decision was made.
    values = _api(f"api/v2/pipeline/{uuid(pipeline)}/values")
    required = {
        "pipeline.id": pipeline,
        "pipeline.event.name": "pull_request" if number else "api",
        "pipeline.git.revision": revision,
        "pipeline.config.sha": revision,
        "pipeline.config.repository.name": REPOSITORY,
    }
    if not isinstance(values, dict):
        return None
    base = ""
    if number:
        base = values.get("pipeline.event.github.pull_request.base.sha")
        if not isinstance(base, str) or not re.fullmatch("[a-f0-9]{40}", base):
            return None
        required.update(
            {
                "pipeline.event.github.pull_request.number": number,
                "pipeline.event.github.pull_request.head.sha": revision,
            }
        )
    if any(values.get(key) != value for key, value in required.items()):
        return None
    return dict(
        provider="circleci",
        repository=REPOSITORY,
        run=pipeline,
        pr=str(number) if number else "",
        base=base,
        head=revision,
        checkout=revision,
    )


def _first_success(charges, required, started):
    if sum(item["name"] == SETUP for item, _, _ in charges) != 1:
        return None
    # A web retry may supersede a previous green job while native is still
    # running. Count only a set that was simultaneously successful.
    events = []
    for workflow, _, status in charges:
        begin = _time(workflow["created_at"])
        stop = _time(workflow["ended_at"])
        if stop < begin:
            raise ValueError("CircleCI workflow finished before it was created")
        name = workflow["name"]
        events.append((begin, False, name, begin, status))
        events.append((stop, True, name, begin, status))
    current = {}
    passed = set()
    for time, finished, name, begin, status in sorted(events):
        if not finished:
            current[name] = begin
            passed.discard(name)
        elif current[name] == begin and status == "success":
            passed.add(name)
            if required <= passed:
                return (time - started).total_seconds()
    return None


def _decisions(items, identity):
    for workflow, job, data, stages in items:
        if not identity or not job:
            yield None
            continue
        url = f"https://app.circleci.com/workflow/{workflow}/job/{job}"
        yield decision(data, {**identity, "attempt": workflow, "job": job}, stages, url)


def _diagnostics(workflows, pipeline, revision, number, read):
    builder, _, _, verifier = jobs_config()["circleci"]["jobs"]
    setup = None
    assignment = None
    diagnostics = []
    for workflow, _, _ in workflows[SETUP]:
        job = _job(workflow, "select-workflows")
        records = (
            read(job, ("setup-decision.json", "web-assignment.json")) if job else {}
        )
        diagnostics.append(
            (
                workflow["id"],
                job,
                records.get("setup-decision.json"),
                {"setup", "continuation"},
            )
        )
        if len(workflows[SETUP]) == 1 and job and workflow["jobs"]["total_count"] == 1:
            if workflow["jobs"]["items"][0].get("outcome") == "succeeded":
                setup = job
                assignment = records.get("web-assignment.json")
    modern = bool(assignment or any(data for _, _, data, _ in diagnostics))
    # Once setup requests the shared builder, a missing job listing cannot
    # turn that attempt into a shortcut with complete diagnostics.
    requires_builder = any(
        isinstance(record, dict)
        and record.get("requested_scope") in ("full", "candidate")
        for _, _, record, _ in diagnostics
    )
    for workflow, _, status in workflows[NATIVE]:
        job = _job(workflow, builder)
        if (
            requires_builder
            or _job(workflow, verifier)
            or (job and (modern or status != "success"))
        ):
            modern = True
            records = read(job, ("builder-decision.json",)) if job else {}
            diagnostics.append(
                (
                    workflow["id"],
                    job,
                    records.get("builder-decision.json"),
                    {"builder", "inventory", "preflight", "audit"},
                )
            )
    identity = _identity(pipeline, revision, number) if modern else None
    decisions = list(_decisions(diagnostics, identity))
    return setup, assignment, identity, decisions


def _consistent_diagnostics(records, native):
    if native is None:
        return records
    # If a claimed reason contradicts the verifier, retain the actual
    # execution counts and drop only the misleading attribution.
    expected = {}
    if native.coverage:
        expected = {
            "setup": native.coverage["event"]["scope"],
            "builder": native.coverage["requested"],
        }
    elif native.mode in {"Skipped", "Mr Review"}:
        expected = {"setup": "skip" if native.mode == "Skipped" else "mr_review"}
    return [
        None
        if record
        and record.stage in expected
        and record.scope != expected[record.stage]
        else record
        for record in records
    ]


def _check(run, started, number, charges, proofs, read):
    pipeline = run["id"]
    revision = run["references"]["event"]["attributes"]["vcs"]["revision"]
    if not re.fullmatch("[a-f0-9]{40}", revision):
        raise ValueError("Invalid CircleCI revision")
    elapsed = []
    canceled = failed = total = 0
    workflows = defaultdict(list)
    for item, credits, status in charges:
        workflows[item["name"]].append((item, credits, status))
        total += credits
        seconds = (_time(item["ended_at"]) - started).total_seconds()
        if seconds < 0:
            raise ValueError("CircleCI workflow finished before its pipeline started")
        elapsed.append(seconds)
        if status == "canceled":
            canceled += credits
        elif status != "success":
            failed += credits
    setup, assignment, identity, decisions = _diagnostics(
        workflows, pipeline, revision, number, read
    )
    base = identity["base"] if identity else None
    results = [
        selection(run, workflow, setup, base, read)
        for workflow, _, _ in workflows[NATIVE]
    ]
    modes = {result.mode for result in results}
    mode = modes.pop() if len(modes) == 1 else "Unknown"
    web_jobs = workflows[ci_cost_web.WORKFLOW]
    web = None
    if (
        identity
        and setup
        and assignment
        and (not web_jobs or _clean(charges, PR_WORKFLOWS))
    ):
        web = ci_cost_web.verified(
            assignment,
            dict(
                revision=revision,
                pipeline_id=pipeline,
                setup_job_id=setup,
                event="pull_request" if number else "api",
                pr=identity["pr"],
                base=base,
            ),
            web_jobs,
            proofs,
            _time,
            read,
        )
    # Older pipelines had no web handoff. Once either provider records one,
    # only a verified empty assignment can explain a missing web workflow.
    handoff = assignment is not None or any(
        proof.get("pipeline_id") == pipeline
        and proof.get("revision") == revision
        and proof.get("pr") == str(number)
        and proof.get("setup_job_id") == setup
        for proof in proofs
    )
    required = PR_WORKFLOWS if web_jobs or (handoff and not web) else LEGACY
    clean = _clean(charges, required)
    decisions = _consistent_diagnostics(decisions, results[0] if clean else None)
    return Check(
        started.date(),
        number,
        total,
        max(elapsed),
        _first_success(charges, required, started),
        mode,
        canceled,
        failed,
        pipeline=pipeline,
        revision=revision,
        decisions=tuple(filter(None, decisions)),
        complete=bool(workflows[SETUP]) and all(decisions),
        native=results[0] if clean and results[0].coverage else None,
        web=web if clean else None,
        web_credits=sum(credits for _, credits, _ in web_jobs),
    )


def _controls(scope, prices, end, revisions, read):
    controls = defaultdict(list)
    for run, vcs, started in _runs(scope, "api"):
        if vcs["revision"] not in revisions:
            continue
        charges = list(_charges(run, prices, end))
        if charges:
            check = _check(run, started, 0, charges, (), read)
            if (
                check.selection == "Full"
                and check.comparison
                and check.web
                and check.web.full
                and check.web.assignment["tree"]
                == check.native.coverage["event"]["tree"]
            ):
                controls[check.comparison].append(check.credits)
    return {key: median(amounts) for key, amounts in controls.items()}


def pr_checks(start, end, project, workflows, *, proofs=()):
    """Charge setup, native and web work once per PR pipeline, including retries."""
    project_id = uuid(_api(f"api/v2/project/{project}")["id"])
    scope = {
        "project_ids": [project_id],
        "from": f"{start}T00:00:00Z",
        "to": f"{end}T00:00:00Z",
    }
    prices = {}
    for _, name, amount, status, key in workflows:
        if key in prices:
            raise ValueError(f"Duplicate CircleCI charge for {key}")
        prices[key] = (name, amount, status)
    # Failed-job reruns can reference a job from a preceding attempt.
    # Reuse each immutable record only for the duration of this collection.
    read = cache(circle_records)
    checks = []
    for run, vcs, started in _runs(scope, "pull_request"):
        [pr] = vcs["pull_requests"]
        number = pr["number"]
        if type(number) is not int or number < 1:
            raise ValueError(f"Invalid PR for pipeline {run['id']}")
        charges = list(_charges(run, prices, end))
        if charges:
            checks.append(_check(run, started, number, charges, proofs, read))

    eligible = [
        c for c in checks if c.selection == "Affected" and c.comparison and c.web
    ]
    controls = (
        _controls(scope, prices, end, {c.revision for c in eligible}, read)
        if eligible
        else {}
    )
    for check in checks:
        if check.selection == "Affected" and check.comparison and check.web:
            check = replace(check, control=controls.get(check.comparison))
        yield check
