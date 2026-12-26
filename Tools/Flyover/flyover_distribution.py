"""Reserve a main commit, then publish each verified CircleCI capture independently."""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
from urllib.error import HTTPError
from urllib.request import Request, build_opener

from Tools.circleci_pipeline import (
    ArchiveTimeout,
    ArtifactRedirects,
    CircleCI,
    artifact_url,
    uuid,
    wait_for_archive,
)
from Tools.Flyover.flyover_apps import load_apps
from Tools.Flyover.flyover_bundle import MAX_BYTES, Asset, Capture, unpack_capture
from Tools.Flyover.flyover_releases import GitHub, Release, validate_run


@dataclass(frozen=True)
class CaptureRequest:
    sha: str

    def __post_init__(self):
        if not re.fullmatch(r"[0-9a-f]{40}", self.sha):
            raise ValueError("An exact main commit is required")

    @property
    def parameters(self):
        return {"flyover_export": "true", "flyover_sha": self.sha}


def download(url: str, output: Path, token: str) -> None:
    request = Request(artifact_url(url))
    request.add_unredirected_header("Circle-Token", token)
    with (
        build_opener(ArtifactRedirects).open(request, timeout=120) as response,
        output.open("xb") as target,
    ):
        size = 0
        while chunk := response.read(1024 * 1024):
            size += len(chunk)
            if size > MAX_BYTES:
                raise ValueError("Flyover download exceeds the size budget")
            target.write(chunk)


class CapturePipeline(CircleCI):
    def select_artifact(self, items):
        # The shared poller has verified the job and workflow. A missing app must
        # not invalidate another app's artifact in this same listing.
        return items


def _artifact(items: list[dict], app_id: str) -> str:
    path = f"flyover/{app_id}/capture.zip"
    matches = [item for item in items if item.get("path") == path]
    if len(matches) != 1:
        raise ValueError("Expected one worker artifact for this app")
    return artifact_url(matches[0]["url"])


def _has_results(github: GitHub, sha: str, tags: dict[str, str]) -> bool:
    tagged = any(
        tag.startswith("flyover-capture-") and target == sha
        for tag, target in tags.items()
    )
    return tagged or any(release.capture.commit == sha for release in github.releases())


def start(
    github: GitHub, client: CapturePipeline, definition: str, request: CaptureRequest
) -> str | None:
    # Validate local arguments before acquiring a tag that might be permanent.
    definition = uuid(definition)
    sha = request.sha
    tag = f"flyover-run-{sha}"
    tags = github.tags()
    if tag in tags:
        return None
    if _has_results(github, sha, tags):
        return None
    if github.main() != sha:
        raise ValueError("Main advanced before admission")
    github.create_tag(tag, sha)
    try:
        return client.start(definition, request)
    except HTTPError as error:
        # A timeout, lost reply or malformed success may hide a running Mac.
        # Clear only this invocation's confirmed rejection, under the daily queue.
        error.close()
        if error.code in (400, 401, 403, 404, 422):
            current = github.tags()
            if current.get(tag) == sha and not _has_results(github, sha, current):
                github.check_tag(tag, sha)
                github.api(f"git/refs/tags/{tag}", "--method", "DELETE")
        raise


def _upload(github: GitHub, draft: Release, archive: Path) -> Release:
    for attempt in range(2):
        try:
            github.upload(draft, archive)
        except (OSError, subprocess.SubprocessError):
            # A lost acknowledgement can mean the exact bytes are already there.
            state = github.refresh(draft)
            if attempt == 0 and state.published is None and state.data["assets"] == []:
                continue
            return state
        return github.refresh(draft)


def _finish(github: GitHub, draft: Release, asset: Asset) -> None:
    capture = draft.capture
    if draft.published is not None or draft.uploaded() != asset:
        raise ValueError("Flyover draft does not match the verified capture")
    github.check_tag(capture.tag, capture.commit)
    if github.main() != capture.commit:
        raise ValueError("Main advanced before Flyover publication")
    try:
        github.publish(draft)
    except (OSError, subprocess.SubprocessError, ValueError):
        # Never replay a publish. The authoritative release resolves a lost reply.
        pass
    published = github.refresh(draft)
    if published.published is None or published.uploaded() != asset:
        raise ValueError("Could not confirm Flyover publication")


def _publish_app(
    github: GitHub,
    capture: Capture,
    archive: Path,
    run: str,
    attempt: str,
    pipeline: str,
) -> None:
    with archive.open("rb") as stream, tempfile.TemporaryDirectory() as temporary:
        _, asset = unpack_capture(stream, Path(temporary), capture, expected=None)
    notes = json.dumps(
        {
            "tag": capture.tag,
            "run": run,
            "attempt": attempt,
            "pipeline": pipeline,
            "size": asset.size,
            "digest": asset.digest,
        }
    )
    draft = github.create_draft(capture, notes)
    if (
        draft.published is not None
        or draft.data["body"] != notes
        or draft.data["assets"] != []
    ):
        raise ValueError("Expected a new, empty Flyover draft")
    uploaded = _upload(github, draft, archive)
    _finish(github, uploaded, asset)


def recover_draft(github: GitHub, capture: Capture) -> None:
    """Manual recovery never runs a test or replaces a release asset."""
    github.check_tag(f"flyover-run-{capture.commit}", capture.commit)
    draft = next(release for release in github.releases() if release.capture == capture)
    if draft.published is not None:
        raise ValueError("Expected an unpublished draft")
    proof = draft.receipt
    run = github.api(f"actions/runs/{proof['run']}/attempts/{proof['attempt']}")
    if (
        run["head_sha"] != capture.commit
        or str(run["id"]) != proof["run"]
        or str(run["run_attempt"]) != proof["attempt"]
        or run["head_branch"] != "main"
        or run["path"] != ".github/workflows/flyover-daily.yml"
        or run["event"] not in ("schedule", "workflow_dispatch")
        or run["status"] != "completed"
    ):
        raise ValueError("Unverified Flyover draft origin")
    with tempfile.TemporaryDirectory() as temporary:
        archive = Path(temporary) / "capture.zip"
        expected = github.download(draft, archive)
        with archive.open("rb") as stream, tempfile.TemporaryDirectory() as directory:
            unpack_capture(stream, Path(directory), capture, expected=expected)
    _finish(github, github.refresh(draft), expected)


def _report(error: Exception, context: str) -> None:
    # HTTP errors and subprocess arguments can contain tokens and signed URLs.
    if isinstance(error, HTTPError):
        error.close()
        reason = f"HTTP {error.code}"
    else:
        reason = type(error).__name__
    print(f"error: {context} ({reason})", file=sys.stderr)


def _request_pages(github: GitHub, published: list[str]) -> bool:
    try:
        github.request_pages()
    except (OSError, subprocess.SubprocessError) as error:
        _report(
            error,
            f"Published {', '.join(published)} but could not request Pages. "
            "Start App Install Site on main",
        )
        return False
    return True


def publish(github: GitHub, sha: str, recover: str = "") -> bool:
    request = CaptureRequest(sha)
    if os.environ["GITHUB_SHA"] != sha:
        raise ValueError("Daily workflow and checkout disagree")
    apps = load_apps()
    if recover:
        if recover not in {app.app_id for app in apps}:
            raise ValueError("Unknown Flyover app")
        recover_draft(github, Capture(recover, sha))
        return _request_pages(github, [recover])

    run, attempt = os.environ["GITHUB_RUN_ID"], os.environ["GITHUB_RUN_ATTEMPT"]
    validate_run(run, attempt)
    client = CapturePipeline(
        os.environ["CIRCLECI_PROJECT"],
        os.environ["CIRCLECI_TOKEN"],
        workflow="Flyover Export",
        job="Export Flyover",
        artifact=None,
    )
    pipeline = start(github, client, os.environ["CIRCLECI_PIPELINE"], request)
    if pipeline is None:
        print(f"Flyover already reserved {sha}. No new capture requested.")
        return True
    print(f"Waiting for Flyover capture pipeline {pipeline}", flush=True)
    items = wait_for_archive(client, pipeline)
    published = []
    for app in apps:
        try:
            with tempfile.TemporaryDirectory() as temporary:
                archive = Path(temporary) / "capture.zip"
                download(_artifact(items, app.app_id), archive, client.token)
                _publish_app(
                    github, Capture(app.app_id, sha), archive, run, attempt, pipeline
                )
                published.append(app.app_id)
                print(f"Published Flyover capture for {app.app_id} at {sha}")
        except Exception as error:
            _report(error, f"Flyover publication failed for {app.app_id}")
    if not published:
        return False
    requested = _request_pages(github, published)
    return requested and len(published) == len(apps)


def main(arguments=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--sha", required=True)
    parser.add_argument(
        "--recover", default="", help="Finish this app's verified current-main draft"
    )
    args = parser.parse_args(arguments)
    try:
        return (
            0
            if publish(GitHub(os.environ["GITHUB_REPOSITORY"]), args.sha, args.recover)
            else 1
        )
    except ArchiveTimeout as error:
        error.report()
    except Exception as error:
        _report(error, "Flyover publication did not complete")
    return 1


if __name__ == "__main__":
    sys.exit(main())
