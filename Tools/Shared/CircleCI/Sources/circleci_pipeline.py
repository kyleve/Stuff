"""Shared CircleCI pipeline and artifact selection transport."""

from enum import Enum
import json
import os
import re
import sys
import time
from urllib.error import HTTPError
from urllib.parse import quote, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener
from uuid import UUID


class NoRedirects(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def request_json(request):
    with build_opener(NoRedirects).open(request, timeout=120) as response:
        return json.load(response)


def uuid(value):
    if not isinstance(value, str):
        raise ValueError("CircleCI returned an invalid identifier")
    return str(UUID(value))


def artifact_url(value):
    parsed = urlsplit(value)
    if (
        parsed.scheme != "https"
        or not parsed.hostname
        or parsed.port is not None
        or parsed.username is not None
        or parsed.password is not None
        or not parsed.hostname.endswith(".circle-artifacts.com")
    ):
        raise ValueError("Expected a CircleCI HTTPS artifact URL")
    return value


class ArtifactRedirects(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        parsed = urlsplit(newurl)
        if (
            parsed.scheme != "https"
            or not parsed.hostname
            or parsed.port is not None
            or parsed.username is not None
            or parsed.password is not None
            or not parsed.hostname.endswith((".circle-artifacts.com", ".amazonaws.com"))
        ):
            raise ValueError("Unexpected CircleCI artifact redirect")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


class PendingArchive(Enum):
    NO_POLL = "No poll completed."
    PIPELINE_404 = "The pipeline lookup returned HTTP 404."
    WORKFLOWS_404 = "The workflow lookup returned HTTP 404."
    SETUP_ONLY = "The API only listed setup workflows."
    MISSING = "The API did not list the requested workflow."
    RUNNING = "The API reported the workflow was running."
    ON_HOLD = "The API reported the workflow was on hold."


class ArchiveTimeout(ValueError):
    """Safe to log even when other errors can contain credentials or signed URLs."""

    def __init__(self, pipeline: str, timeout: int, pending: PendingArchive):
        super().__init__(
            f"CircleCI archive polling timed out after {timeout} seconds. "
            f"{pending.value} The API can lag behind the build. "
            f"Check https://app.circleci.com/pipeline/{uuid(pipeline)} and "
            "https://status.circleci.com/ before rerunning this GitHub workflow."
        )

    def report(self):
        # Surface the timeout on the run summary even when the job log is collapsed.
        prefix = (
            "::error::" if os.environ.get("GITHUB_ACTIONS") == "true" else "error: "
        )
        print(f"{prefix}{self}", file=sys.stderr)


class Pipeline:
    """Credentials go only to CircleCI services and never follow redirects."""

    def __init__(self, project, token, transport=request_json, *, workflow):
        if (
            not re.fullmatch(
                r"(?:circleci|gh|github)/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", project
            )
            or any(part in (".", "..") for part in project.split("/"))
            or not token
        ):
            raise ValueError("CircleCI project slug and API token are required")
        self.workflow = workflow
        self.project = project
        self.token = token
        self.transport = transport

    def request(self, method, path, value=None):
        return self.transport(
            Request(
                f"https://circleci.com/api/v2/{path}",
                method=method,
                data=json.dumps(value).encode() if value is not None else None,
                headers={
                    "Circle-Token": self.token,
                    "Content-Type": "application/json",
                },
            )
        )

    def items(self, path):
        result, seen = [], set()
        page = path
        for _ in range(100):
            response = self.request("GET", page)
            result.extend(response["items"])
            token = response.get("next_page_token")
            if not token:
                return result
            if token in seen:
                raise ValueError("CircleCI repeated an API page")
            seen.add(token)
            page = f"{path}?page-token={quote(token, safe='')}"
        raise ValueError("CircleCI returned too many API pages")

    def start(self, definition, request):
        response = self.request(
            "POST",
            f"project/{self.project}/pipeline/run",
            {
                "definition_id": uuid(definition),
                "config": {"branch": "main"},
                "checkout": {"branch": "main"},
                "parameters": request.parameters,
            },
        )
        if "id" not in response:
            raise ValueError(
                "CircleCI did not create a pipeline; check pipeline skip rules"
            )
        return uuid(response["id"])

    def completed_workflow(self, pipeline, *, require_setup=False):
        """Return a successful workflow ID or the reason to keep polling."""
        try:
            state = self.request("GET", f"pipeline/{pipeline}")
        except HTTPError as error:
            if error.code != 404:
                raise
            # Accepted pipelines can precede their availability on the read API.
            # The caller's polling deadline bounds discovery retries.
            error.close()
            return PendingArchive.PIPELINE_404
        if (
            (require_setup and state.get("id") != pipeline)
            or state.get("project_slug") != self.project
            or state.get("errors")
            or state.get("state") == "errored"
        ):
            raise ValueError(
                "CircleCI pipeline failed configuration or project validation"
            )
        try:
            pipeline_workflows = self.items(f"pipeline/{pipeline}/workflow")
            workflows = [
                item for item in pipeline_workflows if item["name"] == self.workflow
            ]
        except HTTPError as error:
            if error.code != 404:
                raise
            error.close()
            return PendingArchive.WORKFLOWS_404
        if not workflows or require_setup:
            # Setup can fail before continuation creates the requested workflow.
            for workflow in pipeline_workflows:
                if workflow.get("tag") == "setup" and workflow["status"] in (
                    "failed",
                    "canceled",
                    "error",
                    "unauthorized",
                    "not_run",
                ):
                    raise ValueError(
                        f"CircleCI setup workflow ended with status {workflow['status']}"
                    )
        if not workflows:
            if pipeline_workflows and all(
                item.get("tag") == "setup" for item in pipeline_workflows
            ):
                return PendingArchive.SETUP_ONLY
            return PendingArchive.MISSING
        if len(workflows) != 1 or workflows[0]["pipeline_id"] != pipeline:
            raise ValueError(
                "CircleCI workflow is ambiguous; rerun the GitHub controller"
            )
        workflow = workflows[0]
        if workflow["status"] == "running":
            return PendingArchive.RUNNING
        if workflow["status"] == "on_hold":
            return PendingArchive.ON_HOLD
        if workflow["status"] != "success":
            raise ValueError(
                f"CircleCI workflow ended with status {workflow['status']}"
            )
        if require_setup:
            setup = [item for item in pipeline_workflows if item.get("tag") == "setup"]
            if (
                len(setup) != 1
                or setup[0]["pipeline_id"] != pipeline
                or setup[0]["status"] != "success"
                or uuid(setup[0]["id"]) == uuid(workflow["id"])
            ):
                raise ValueError("CircleCI setup did not succeed on this pipeline")
        return uuid(workflow["id"])


class CircleCI(Pipeline):
    """Select an artifact from a completed publication workflow."""

    def __init__(
        self, project, token, transport=request_json, *, workflow, job, artifact
    ):
        super().__init__(project, token, transport, workflow=workflow)
        self.job = job
        self.artifact_path = artifact

    def artifact(self, pipeline):
        """Return the archive location, a consumer marker, or the reason to keep polling."""
        workflow = self.completed_workflow(pipeline)
        if isinstance(workflow, PendingArchive):
            return workflow
        jobs = [
            item
            for item in self.items(f"workflow/{workflow}/job")
            if item["name"] == self.job
        ]
        if (
            len(jobs) != 1
            or jobs[0]["status"] != "success"
            or type(jobs[0].get("job_number")) is not int
        ):
            raise ValueError("CircleCI artifact job did not succeed")
        return self.select_artifact(
            self.items(f"project/{self.project}/{jobs[0]['job_number']}/artifacts")
        )

    def select_artifact(self, items):
        artifacts = [item for item in items if item["path"] == self.artifact_path]
        if len(artifacts) != 1:
            raise ValueError("CircleCI job must contain exactly one requested artifact")
        return artifact_url(artifacts[0]["url"])


def poll_result(lookup, pipeline, *, timeout, clock=time.monotonic, sleep=time.sleep):
    deadline = clock() + timeout
    pending = PendingArchive.NO_POLL
    while clock() < deadline:
        result = lookup(pipeline)
        if not isinstance(result, PendingArchive):
            return result
        pending = result
        sleep(15)
    return pending


def wait_for_archive(
    client, pipeline, *, timeout=3600, clock=time.monotonic, sleep=time.sleep
):
    result = poll_result(
        client.artifact, pipeline, timeout=timeout, clock=clock, sleep=sleep
    )
    if isinstance(result, PendingArchive):
        raise ArchiveTimeout(pipeline, timeout, result)
    return result
