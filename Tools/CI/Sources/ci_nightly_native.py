"""Run the full iOS gate for one scheduled main revision."""

from functools import partial
import json
import os
import re
import subprocess
import sys
import time
from urllib.error import HTTPError

from Tools.CI.Sources.ci_native_evidence import verified_coverage_jobs
from Tools.Shared.CircleCI.Sources.circleci_pipeline import (
    Pipeline,
    PendingArchive,
    poll_result,
    request_json,
)
from Tools.repository import repository_root


class FullGate:
    parameters = {"manual_full_gate": "true"}


def scheduled_revision(root, env):
    if (
        env["GITHUB_EVENT_NAME"] != "schedule"
        or env["GITHUB_REF"] != "refs/heads/main"
        or env["CI_DEFAULT_BRANCH"] != "main"
        or not re.fullmatch(r"[0-9a-f]{40}", env["GITHUB_SHA"])
        or not re.fullmatch(r"[\w.-]+/[\w.-]+", env["GITHUB_REPOSITORY"], re.ASCII)
    ):
        raise ValueError
    # Keep controller credentials out of the checkout check.
    sha = subprocess.check_output(
        ["git", "rev-parse", "HEAD"], cwd=root, env={}, text=True, timeout=10
    ).strip()
    if sha != env["GITHUB_SHA"]:
        raise ValueError
    return sha


def main(*, transport=request_json, clock=time.monotonic, sleep=time.sleep):
    stage = "verify the scheduled main checkout"
    try:
        root = repository_root(__file__)
        env = os.environ
        sha = scheduled_revision(root, env)
        names = json.loads((root / "Tools/CI/ci-validation-jobs.json").read_text())[
            "circleci"
        ]
        required = names["jobs"]
        if not required or len(set(required)) != len(required):
            raise ValueError
        stage = "request full native validation"
        client = Pipeline(
            env["CIRCLECI_PROJECT_SLUG"],
            env["CIRCLECI_TOKEN"],
            transport,
            workflow=names["workflow"],
        )
        pipeline = client.start(env["CIRCLECI_PIPELINE_DEFINITION_ID"], FullGate())
        print(f"Waiting for https://app.circleci.com/pipeline/{pipeline}", flush=True)
        stage = "verify CircleCI setup and the iOS workflow"
        workflow = poll_result(
            partial(client.completed_workflow, require_setup=True),
            pipeline,
            timeout=7200,
            clock=clock,
            sleep=sleep,
        )
        if isinstance(workflow, PendingArchive):
            print(f"CircleCI validation timed out. {workflow.value}", file=sys.stderr)
            return 1
        # The trigger resolves main by branch. Both revisions can drift while
        # GitHub waits for a runner, even if the resulting workflow succeeds.
        stage = "verify the scheduled checkout and configuration revisions"
        repository = "https://github.com/" + env["GITHUB_REPOSITORY"]
        values = client.request("GET", f"pipeline/{pipeline}/values")
        expected = {
            "pipeline.id": pipeline,
            "pipeline.project.slug": client.project,
            "pipeline.event.name": "api",
            "pipeline.git.repo_url": repository,
            "pipeline.git.branch": "main",
            "pipeline.git.revision": sha,
            "pipeline.config.repository.url": repository,
            "pipeline.config.file_path": ".circleci/config.yml",
            "pipeline.config.ref": "refs/heads/main",
            "pipeline.config.sha": sha,
        }
        if any(values.get(name) != value for name, value in expected.items()):
            print(
                f"CircleCI did not match scheduled main {sha}. Main may have moved.",
                file=sys.stderr,
            )
            return 1

        stage = "verify all native workers"
        jobs = client.items(f"workflow/{workflow}/job")
        if not verified_coverage_jobs(jobs, required):
            raise ValueError
        if "GITHUB_OUTPUT" in env:
            with open(env["GITHUB_OUTPUT"], "a") as output:
                print(f"pipeline_id={pipeline}", file=output)
        print(
            f"Full native validation passed for {sha} at https://app.circleci.com/workflow/{workflow}"
        )
        return 0
    except Exception as error:
        # A transport failure can contain headers or response data.
        category = type(error).__name__
        if isinstance(error, HTTPError):
            error.close()
            category = f"HTTP {error.code}"
        print(f"Could not {stage} ({category}).", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
