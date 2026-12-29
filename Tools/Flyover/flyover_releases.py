"""GitHub records shared by capture admission, publication, lookup and retention."""

from __future__ import annotations

from dataclasses import dataclass
from datetime import datetime
import json
from pathlib import Path
import re
import subprocess
from uuid import UUID

from Tools.Flyover.flyover_bundle import Asset, Capture


def validate_run(run: str, attempt: str) -> None:
    if not all(
        isinstance(value, str) and re.fullmatch(r"[1-9][0-9]*", value)
        for value in (run, attempt)
    ):
        raise ValueError("Invalid GitHub run identity")


@dataclass(frozen=True)
class Release:
    capture: Capture
    identifier: int
    published: datetime | None
    data: dict

    @classmethod
    def read(cls, data: dict) -> Release:
        capture = Capture.from_tag(data["tag_name"])
        identifier = data["id"]
        if (
            type(identifier) is not int
            or identifier <= 0
            or type(data["draft"]) is not bool
        ):
            raise ValueError("Invalid Flyover release identity")
        published = None
        if not data["draft"]:
            published = datetime.fromisoformat(
                data["published_at"].replace("Z", "+00:00")
            )
            if published.utcoffset() is None:
                raise ValueError("Flyover publication time needs a time zone")
        return cls(capture, identifier, published, data)

    @property
    def receipt(self) -> dict:
        receipt = json.loads(self.data["body"])
        validate_run(receipt.get("run"), receipt.get("attempt"))
        pipeline = receipt.get("pipeline")
        if (
            receipt.get("tag") != self.capture.tag
            or not isinstance(pipeline, str)
            or str(UUID(pipeline)) != pipeline
        ):
            raise ValueError("Invalid Flyover capture origin")
        return receipt

    def uploaded(self) -> Asset:
        assets = self.data["assets"]
        if (
            self.data["prerelease"] is not True
            or len(assets) != 1
            or assets[0]["name"] != "capture.zip"
            or assets[0]["state"] != "uploaded"
            or type(assets[0]["id"]) is not int
            or assets[0]["id"] <= 0
        ):
            raise ValueError("Expected one uploaded Flyover capture")
        actual = Asset(assets[0]["size"], assets[0]["digest"])
        receipt = self.receipt
        if Asset(receipt["size"], receipt["digest"]) != actual:
            raise ValueError("The asset differs from the original worker ZIP")
        return actual


def latest_by_app(releases: list[Release]) -> dict[str, Release]:
    """Only publication time and the release ID order captures. Never order SHAs."""
    latest = {}
    for release in releases:
        if release.published is None:
            continue
        app = release.capture.app_id
        previous = latest.get(app)
        if previous is None or (release.published, release.identifier) > (
            previous.published,
            previous.identifier,
        ):
            latest[app] = release
    return latest


def _commit(ref: dict, expected: str) -> str:
    if (
        ref["ref"] != expected
        or ref["object"]["type"] != "commit"
        or not re.fullmatch("[a-f0-9]{40}", ref["object"]["sha"])
    ):
        raise ValueError("Expected a direct Git commit reference")
    return ref["object"]["sha"]


class GitHub:
    """Run gh without exposing request data or signed URLs to the workflow log."""

    def __init__(self, repository: str):
        if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository):
            raise ValueError("Invalid repository name")
        self.repository = repository

    def _run(self, *args: str, output=subprocess.PIPE):
        return subprocess.run(
            ["gh", *args],
            check=True,
            stdout=output,
            stderr=subprocess.PIPE,
            timeout=180,
        ).stdout

    def api(self, path: str, *options: str):
        data = self._run("api", f"repos/{self.repository}/{path}", *options)
        return json.loads(data) if data else None

    def _list(self, path: str) -> list[dict]:
        pages = self.api(path, "--paginate", "--slurp")
        if (
            not isinstance(pages, list)
            or not pages
            or any(not isinstance(page, list) for page in pages)
        ):
            raise ValueError("Incomplete GitHub inventory")
        return [row for page in pages for row in page]

    def releases(self) -> list[Release]:
        releases = []
        tags = set()
        identifiers = set()
        for row in self._list("releases?per_page=100"):
            if not row["tag_name"].startswith("flyover-capture-"):
                continue
            release = Release.read(row)
            if release.identifier in identifiers or release.capture.tag in tags:
                raise ValueError("Duplicate Flyover release identity")
            tags.add(release.capture.tag)
            identifiers.add(release.identifier)
            releases.append(release)
        return releases

    def main(self) -> str:
        return _commit(self.api("git/ref/heads/main"), "refs/heads/main")

    def tags(self) -> dict[str, str]:
        result = {}
        for ref in self._list("git/matching-refs/tags/flyover-"):
            name = ref["ref"].removeprefix("refs/tags/")
            if name.startswith(("flyover-run-", "flyover-capture-")):
                if name in result:
                    raise ValueError("Duplicate Flyover tag")
                sha = _commit(ref, f"refs/tags/{name}")
                expected = (
                    Capture.from_tag(name).commit
                    if name.startswith("flyover-capture-")
                    else name.removeprefix("flyover-run-")
                )
                if expected != sha:
                    raise ValueError("Conflicting Flyover tag")
                result[name] = sha
        return result

    def check_tag(self, tag: str, sha: str) -> None:
        if _commit(self.api(f"git/ref/tags/{tag}"), f"refs/tags/{tag}") != sha:
            raise ValueError("Flyover tag does not point to the capture commit")

    def create_tag(self, tag: str, sha: str) -> None:
        name = f"refs/tags/{tag}"
        created = self.api(
            "git/refs", "--method", "POST", "-f", f"ref={name}", "-f", f"sha={sha}"
        )
        if _commit(created, name) != sha:
            raise ValueError("Could not confirm Flyover tag creation")

    def create_draft(self, capture: Capture, notes: str) -> Release:
        self.create_tag(capture.tag, capture.commit)
        # GitHub's release list can omit a draft it just created. The creation
        # response identifies the exact draft to use for upload and verification.
        created = self.api(
            "releases",
            "--method",
            "POST",
            "-f",
            f"tag_name={capture.tag}",
            "-f",
            f"target_commitish={capture.commit}",
            "-f",
            f"name=Flyover {capture.app_id} at {capture.commit[:10]}",
            "-f",
            f"body={notes}",
            "-F",
            "draft=true",
            "-F",
            "prerelease=true",
            "-f",
            "make_latest=false",
        )
        draft = Release.read(created)
        if (
            draft.capture != capture
            or draft.published is not None
            or created["prerelease"] is not True
            or created["body"] != notes
            or created["assets"] != []
        ):
            raise ValueError("Expected a new, empty Flyover draft for this capture")
        return draft

    def upload(self, draft: Release, archive: Path) -> None:
        # "gh release upload" retries a lost response before we can check
        # whether GitHub already stored the bytes. Send one request by draft ID.
        self._run(
            "api",
            f"https://uploads.github.com/repos/{self.repository}/releases/{draft.identifier}/assets?name=capture.zip",
            "--method",
            "POST",
            "-H",
            "Content-Type: application/zip",
            "--input",
            str(archive),
        )

    def download(self, release: Release, destination: Path) -> Asset:
        asset = release.uploaded()
        identifier = release.data["assets"][0]["id"]
        with destination.open("xb") as target:
            self._run(
                "api",
                f"repos/{self.repository}/releases/assets/{identifier}",
                "-H",
                "Accept: application/octet-stream",
                output=target,
            )
        with destination.open("rb") as stream:
            if Asset.read(stream) != asset:
                raise ValueError(
                    "Downloaded Flyover capture does not match the release"
                )
        return asset

    def refresh(self, draft: Release) -> Release:
        current = Release.read(self.api(f"releases/{draft.identifier}"))
        if (
            current.identifier != draft.identifier
            or current.capture != draft.capture
            or current.data["prerelease"] is not True
            or current.data["body"] != draft.data["body"]
        ):
            raise ValueError("The Flyover release changed during publication")
        return current

    def publish(self, draft: Release) -> None:
        self.api(
            f"releases/{draft.identifier}",
            "--method",
            "PATCH",
            "-F",
            "draft=false",
            "-f",
            "make_latest=false",
        )

    def request_pages(self) -> None:
        self._run(
            "workflow",
            "run",
            "installer-pages.yml",
            "--repo",
            self.repository,
            "--ref",
            "main",
        )
