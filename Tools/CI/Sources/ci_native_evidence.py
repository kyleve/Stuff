"""Verify the native jobs CircleCI ran on a pull request's head."""

from dataclasses import dataclass
from datetime import datetime
from pathlib import Path
import json
import re
from urllib.request import build_opener

from Tools.Shared.CircleCI.Sources.circleci_pipeline import NoRedirects


# GitHub's individual commit statuses retain their creator and are newest first.
# The combined status endpoint drops the creator identity.
CIRCLECI_BOT_ID = 127350680
UUID = r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}"
JOB_URL = re.compile(rf"(https://app\.circleci\.com/workflow/{UUID})/job/({UUID})")


def public_circleci_get(path):
    with build_opener(NoRedirects()).open(
        f"https://circleci.com/api/v2/{path}", timeout=8
    ) as response:
        return json.load(response)


def status_second(timestamp):
    # GitHub statuses have whole-second precision. A status in the same
    # second as CircleCI's fractional start time could be from a later run.
    fmt = "%Y-%m-%dT%H:%M:%S.%f%z" if "." in timestamp else "%Y-%m-%dT%H:%M:%S%z"
    return datetime.strptime(timestamp, fmt).replace(microsecond=0)


def verified_coverage_jobs(items, names):
    """Require one builder, both workers and their successful coverage check."""
    if len(names) != 4 or len(items) != len(names):
        return False
    by_name = {item["name"]: item for item in items}
    if (
        len(by_name) != len(names)
        or by_name.keys() != set(names)
        or len({item["id"] for item in items}) != len(names)
        or any(
            item["status"] != "success" or not re.fullmatch(UUID, item["id"])
            for item in items
        )
    ):
        return False

    # The configured names follow execution order. A retry can leave the
    # same green job names but dependencies on workers from a different run.
    builder, units, snapshots, verifier = names
    for name, parents in (
        (builder, ()),
        (units, (builder,)),
        (snapshots, (builder,)),
        (verifier, (units, snapshots)),
    ):
        job = by_name[name]
        required = {by_name[parent]["id"]: ["success"] for parent in parents}
        dependencies = job.get("dependencies")
        if (
            not isinstance(dependencies, list)
            or sorted(dependencies) != sorted(required)
            or job.get("requires", {}) != required
        ):
            return False
    return True


@dataclass(frozen=True)
class WebAttempt:
    root: Path
    revision: str
    checkout: str
    tree: str
    selection: str
    job: dict


def validated_native_run(
    get,
    head_sha,
    repository,
    pr_number,
    jobs_config,
    *,
    skip_native=False,
    mr_review_only=False,
    base_sha,
    web,
    inventory=None,
    circle_get=public_circleci_get,
):
    """Return the successful CircleCI workflow matching this PR's validation."""
    if not all(re.fullmatch("[0-9a-f]{40}", sha) for sha in (head_sha, base_sha)):
        return None
    if skip_native and mr_review_only:
        return None
    if mr_review_only:
        jobs = [jobs_config["mr_review_job"]]
    elif skip_native:
        jobs = [jobs_config["skipped_job"]]
    else:
        jobs = jobs_config["jobs"]
    if not isinstance(jobs, list) or not jobs or len(jobs) != len(set(jobs)):
        return None
    contexts = {f"ci/circleci: {name}" for name in jobs}
    other_contexts = {
        f"ci/circleci: {name}"
        for name in (
            *jobs_config["jobs"],
            jobs_config["skipped_job"],
            jobs_config["mr_review_job"],
        )
        if name
    } - contexts
    statuses = get(f"commits/{head_sha}/statuses?per_page=100")
    latest = {}
    for status in statuses:
        context = status["context"]
        # Never reach back past a newer validation in a different scope to
        # find matching green statuses from a previous run of the same SHA.
        if context in other_contexts:
            return None
        if context in contexts:
            latest.setdefault(context, status)
            if latest.keys() == contexts:
                break
    if latest.keys() != contexts or len(statuses) >= 100:
        return None

    workflow_urls = set()
    job_ids = {}
    for context, status in latest.items():
        if (
            status["state"] != "success"
            or (status.get("creator") or {}).get("id") != CIRCLECI_BOT_ID
        ):
            return None
        match = JOB_URL.fullmatch(status.get("target_url") or "")
        if not match:
            return None
        workflow_urls.add(match[1])
        job_ids[match[2]] = context.removeprefix("ci/circleci: ")
    if len(workflow_urls) != 1 or len(job_ids) != len(jobs):
        return None
    workflow_url = workflow_urls.pop()
    workflow_id = workflow_url.rsplit("/", 1)[1]
    workflow = circle_get(f"workflow/{workflow_id}")
    pipeline_id = workflow.get("pipeline_id")
    if (
        workflow.get("id") != workflow_id
        or workflow["name"] != jobs_config["workflow"]
        or workflow.get("status") != "success"
        or not isinstance(pipeline_id, str)
        or not re.fullmatch(UUID, pipeline_id)
    ):
        return None

    # A successful verifier checks the setup handoff for this pipeline.
    # Setup itself can fail after continuation, or a retry can replace the
    # original workflow. Neither is evidence for reusing the PR attempt.
    attempts = circle_get(f"pipeline/{pipeline_id}/workflow")
    setups = [item for item in attempts["items"] if item.get("tag") == "setup"]
    runs = [
        item for item in attempts["items"] if item["name"] == jobs_config["workflow"]
    ]
    if (
        attempts.get("next_page_token") is not None
        or len(setups) != 1
        or len(runs) != 1
        or not re.fullmatch(UUID, setups[0]["id"])
        or setups[0]["id"] == workflow_id
        or runs[0]["id"] != workflow_id
        or any(
            item["pipeline_id"] != pipeline_id or item["status"] != "success"
            for item in (setups[0], runs[0])
        )
    ):
        return None

    # A slow workflow can post green results after a newer attempt failed.
    # Another validation started during this workflow makes reuse ambiguous.
    for status in statuses:
        if status["context"] == "ci/circleci: select-workflows":
            # Setup can finish just after creating this workflow. Check its
            # start and failures, including retries that never reached a worker.
            if status["state"] == "success":
                continue
        elif status["context"] not in contexts | other_contexts:
            continue
        match = JOB_URL.fullmatch(status.get("target_url") or "")
        if match and match[1] == workflow_url:
            if job_ids.get(match[2]) != status["context"].removeprefix(
                "ci/circleci: "
            ) or status["state"] not in ("pending", "success"):
                return None
            continue
        if not status.get("created_at") or not workflow.get("created_at"):
            return None
        if status_second(status["created_at"]) >= status_second(workflow["created_at"]):
            return None

    # Match each advertised job ID to its actual name and successful outcome.
    page = circle_get(f"workflow/{workflow_id}/job")
    items = page["items"]
    if (
        page.get("next_page_token") is not None
        or len(items) != len(jobs)
        or {job["id"]: job["name"] for job in items} != job_ids
        or any(job["status"] != "success" for job in items)
    ):
        return None
    if not (skip_native or mr_review_only) and not verified_coverage_jobs(items, jobs):
        return None

    # The app posts the same job contexts for manual and PR workflows. Check
    # the recorded trigger, checkout and configuration before accepting them.
    values = circle_get(f"pipeline/{pipeline_id}/values")
    repository_url = f"https://github.com/{repository}"
    expected = {
        "pipeline.id": pipeline_id,
        "pipeline.project.git_url": repository_url,
        "pipeline.git.repo_url": repository_url,
        "pipeline.git.revision": head_sha,
        "pipeline.config.repository.url": repository_url,
        "pipeline.config.file_path": ".circleci/config.yml",
        "pipeline.config.sha": head_sha,
        "pipeline.event.name": "pull_request",
        "pipeline.event.github.pull_request.base.ref": "main",
        "pipeline.event.github.pull_request.base.sha": base_sha,
        "pipeline.event.github.pull_request.head.sha": head_sha,
        "pipeline.event.github.pull_request.number": pr_number,
    }
    if any(values.get(key) != value for key, value in expected.items()):
        return None

    # Native and web results must both belong to the pipeline verified by
    # this GitHub attempt. Re-read the artifacts to catch later CircleCI retries.
    from Tools.CI.Sources.ci_actions_evidence import verified_pipeline
    from Tools.CI.Sources.ci_routing import web_plan
    from Tools.CI.Sources.ci_web_verifier import verify_pipeline

    if verified_pipeline(web.job) != pipeline_id:
        return None
    preview = web_plan(
        web.root,
        base=base_sha,
        revision=web.revision,
        checkout=web.checkout,
        selection=web.selection,
        inventory=inventory,
    )
    verify_pipeline(
        preview=preview,
        repository=repository,
        event="pull_request",
        base=base_sha,
        revision=head_sha,
        tree=web.tree,
        pr=pr_number,
        pipeline=pipeline_id,
        workflows=attempts,
        run=web.job["run_id"],
        attempt=web.job["run_attempt"],
        get=circle_get,
    )
    return workflow_url
