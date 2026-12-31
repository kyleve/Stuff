"""Find the immutable planning artifact independently in the build and verifier."""

from __future__ import annotations

import os
from pathlib import Path
import re
import time
from urllib.error import HTTPError

from Tools.CI import (
    ios_coverage,
    ios_provider,
    ios_request,
    ios_scope,
    ios_timings,
    validation,
)
from Tools.circleci_pipeline import uuid


def original(event, *, pipeline, workflow, setup, mode):
    """Wait only for the just-submitted setup job and its artifacts to appear."""
    for attempt in range(12):
        if attempt:
            time.sleep(3)
        try:
            source, running = ios_provider.workflows(
                pipeline, event, workflow, validation.read, mode=mode
            )
            if running and running["status"] != "running":
                raise ValueError("Inactive validation workflow")
            if source and (
                uuid(source["id"]) != setup
                or source["status"] not in ("running", "success")
            ):
                raise ValueError("Wrong or failed setup workflow")
            if not running or not source or source["status"] == "running":
                continue
            jobs = list(validation.jobs(setup))
            if not jobs:
                continue
            [job] = jobs
            if job["name"] == "route" and job["status"] in ("queued", "running"):
                continue
            if job["name"] != "route" or job["status"] != "success":
                raise ValueError("Expected one successful setup job")
            files = list(
                ios_provider.artifacts(
                    job["job_number"], "ios/request.json", "ios/schedule.json"
                )
            )
            if len(files) == 2:
                return *files, job
        except HTTPError as error:
            if error.code != 404:
                raise
            error.close()
    raise ValueError("Original setup decision unavailable. Start a fresh pipeline")


def validate(root, env, request, schedule, job):
    event = env["VALIDATION_EVENT"]
    merge = ios_request.git(root, "rev-parse", "HEAD").strip()
    head = env["CI_CHECKOUT_SHA"]
    pr = event == "pull_request"
    expected = {
        "version": 1,
        "event": event,
        "pr": int(env["CI_PR_NUMBER"]) if pr else 0,
        "head": head,
        "merge": merge,
        "config": env["VALIDATION_CONFIG_SHA"],
        "pipeline": uuid(env["CI_PIPELINE"]),
        "setupWorkflow": uuid(env["IOS_SETUP"]),
        "setupJob": uuid(job["id"]),
    }
    layout = env["IOS_LAYOUT"]
    mode = request["work"]["mode"]
    if (
        any(request[k] != v for k, v in expected.items())
        or mode != env["IOS_MODE"]
        or mode not in ("full", "focused", "empty")
        or ios_request.digest(request) != env["IOS_REQUEST_DIGEST"]
        or merge != env["IOS_MERGE"]
        or head != expected["config"]
        or layout != schedule["layout"]
        or env["IOS_EXECUTOR"]
        != ("m4-pro-medium" if layout == "serial" else "m4-pro-large")
    ):
        raise ValueError("The continuation differs from the original setup decision")
    base = request["base"]
    if pr:
        main = ios_request.git(root, "rev-parse", "refs/remotes/origin/main").strip()
        parents = ios_request.git(
            root, "show", "-s", "--format=%P", "HEAD", "--"
        ).split()
        if (
            not expected["pr"] > 0
            or env["CI_HEAD_SHA"] != head
            or env["CI_BASE_REF"] != "main"
            or base != main
            or parents != [main, head]
        ):
            raise ValueError("Expected the current bottom PR merge")
        return
    if merge != head or (event != "api" and env["CI_BRANCH"] != "main"):
        raise ValueError("Expected the exact triggering checkout")
    if event == "push":
        # A later main push does not invalidate this one's frozen range.
        if base is None and mode == "full":
            return
        if not (
            isinstance(base, str)
            and re.fullmatch("[0-9a-f]{40}", base)
            and base != head
            and ios_request.git(root, "merge-base", base, head).strip() == base
        ):
            raise ValueError("Expected a verified previous main tip")
    elif event not in ("api", "schedule") or base is not None or mode != "full":
        raise ValueError("Manual and daily validation must run in full")


def load(root, env):
    request, schedule, setup = original(
        env["VALIDATION_EVENT"],
        pipeline=uuid(env["CI_PIPELINE"]),
        workflow=uuid(env["CIRCLE_WORKFLOW_ID"]),
        setup=uuid(env["IOS_SETUP"]),
        mode=env["IOS_MODE"],
    )
    validate(root, env, request, schedule, setup)
    return request, setup


def verify(root, env):
    started = time.monotonic()
    request, setup = load(root, env)
    workflow = uuid(env["CIRCLE_WORKFLOW_ID"])
    layout = env["IOS_LAYOUT"]
    directory = root / ".build/ci-test-build"
    jobs = list(validation.jobs(workflow))
    ids = validation.verify(
        directory / "checks",
        jobs,
        workflow=workflow,
        layout=layout,
        verifier=env["CIRCLE_WORKFLOW_JOB_ID"],
        commit=request["merge"],
        config=request["config"],
        event=request["event"],
    )
    source = ios_scope.inventory(root)
    receipts = ios_coverage.verify(
        root, directory, request, layout, source=source, workflow=workflow, jobs=ids
    )
    try:
        # Leave 30 seconds for Git and five for finishing the 120-second check.
        if time.monotonic() - started > 70:
            raise TimeoutError("No time left for optional measurements")
        with ios_provider.lookup_budget(15):
            measured_jobs = ios_provider.durations(jobs, ids, layout)
            ios_timings.write(
                root / "ios-timings.json",
                root,
                directory,
                request,
                layout,
                receipts,
                source=source,
                workflow=workflow,
                jobs=measured_jobs,
                setup=ios_provider.measured(setup),
            )
    except ios_provider.UNAVAILABLE as error:
        print(f"Timings unavailable ({type(error).__name__})")
    ios_request.recheck_refs(root, request)


def main():
    request, _ = load(ios_request.ROOT, os.environ)
    path = Path(".build/ios-request.json")
    path.parent.mkdir(exist_ok=True)
    with path.open("xb") as output:
        output.write(ios_request.canonical(request))


if __name__ == "__main__":
    main()
