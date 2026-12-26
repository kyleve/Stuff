"""Publish a signed IPA once per build, verifying the asset before publication."""

import hashlib
import json
import re
from typing import Optional
from urllib.request import Request

from Tools.InstallerKit.github_api import API_VERSION, request_json
from Tools.InstallerKit.Catalog.src.installer_catalog.installation import (
    asset_url,
    release_tag,
)


MAX_IPA_BYTES = 2 * 1024**3  # The release size must be strictly below this limit.


def validate_ipa_size(size):
    if not 0 < size < MAX_IPA_BYTES:
        raise ValueError("Release IPA must be nonempty and smaller than 2 GiB")


def _verified_release_id(release, tag, body):
    if (
        release.get("tag_name") != tag
        or release.get("body") != body
        or release.get("prerelease") is not True
        or type(release.get("draft")) is not bool
    ):
        raise ValueError("Existing release does not match this build")
    release_id = release.get("id")
    if type(release_id) is not int or release_id < 1:
        raise ValueError("Invalid GitHub release identity")
    return release_id


class GitHubReleases:
    def __init__(self, repository, token, transport=request_json):
        if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository):
            raise ValueError("Invalid GitHub repository")
        if not token or "\n" in token or "\r" in token:
            raise ValueError("GH_TOKEN is required to publish releases")
        self.repository = repository
        self.token = token
        self.transport = transport

    def request(self, method, path, value=None, *, binary=None, allow_missing=False):
        host = "uploads.github.com" if binary is not None else "api.github.com"
        body = (
            binary
            if binary is not None
            else json.dumps(value).encode()
            if value is not None
            else None
        )
        return self.transport(
            Request(
                f"https://{host}/repos/{self.repository}{path}",
                method=method,
                data=body,
                headers={
                    "Authorization": f"Bearer {self.token}",
                    "Accept": "application/vnd.github+json",
                    "Content-Type": "application/octet-stream"
                    if binary is not None
                    else "application/json",
                    "X-GitHub-Api-Version": API_VERSION,
                },
            ),
            allow_missing=allow_missing,
        )

    def _listing(self, path):
        # Only an actual list can establish that a previous write is missing.
        items = self.request("GET", path)
        if not isinstance(items, list) or any(
            not isinstance(item, dict) for item in items
        ):
            raise ValueError("Invalid GitHub release or asset listing")
        return items

    def find(self, tag):
        release = self.request("GET", f"/releases/tags/{tag}", allow_missing=True)
        if release is not None:
            return release
        # The tag endpoint returns published releases. Inspect drafts to recover
        # an interrupted upload without creating duplicate releases.
        page = 1
        while True:
            releases = self._listing(f"/releases?per_page=100&page={page}")
            matches = []
            for release in releases:
                listed_tag = release.get("tag_name")
                if not isinstance(listed_tag, str):
                    raise ValueError("Invalid tag in GitHub release listing")
                if listed_tag == tag:
                    matches.append(release)
            if len(matches) > 1:
                raise ValueError("Multiple releases use this build tag")
            if matches:
                return matches[0]
            if len(releases) < 100:
                return None
            page += 1

    def publish(
        self, contents: bytes, app_id, channel, identifier, source_sha, notes
    ) -> Optional[str]:
        """Return the verified URL, or skip a main build superseded before tagging."""
        tag = release_tag(app_id, channel, identifier)
        expected_url = asset_url(self.repository, app_id, channel, identifier)
        if not re.fullmatch(r"[0-9a-f]{40}", source_sha):
            raise ValueError("Invalid build commit")
        if not isinstance(contents, bytes):
            raise TypeError("Release IPA must be immutable bytes")
        size = len(contents)
        validate_ipa_size(size)
        digest = "sha256:" + hashlib.sha256(contents).hexdigest()
        repository = self.request("GET", "")
        if (
            repository.get("visibility") != "public"
            or repository.get("private") is not False
        ):
            raise ValueError("Direct installation requires a public release repository")
        body = (
            f"{notes}\n\nSource: https://github.com/{self.repository}/commit/{source_sha}\n"
            f"Build: {identifier['run']}.{identifier['attempt']}\nIPA SHA-256: {digest[7:]}"
        )
        release = self.find(tag)
        if release is None:
            # GITHUB_TOKEN cannot tag PR commits that modify workflow files.
            # The tag anchors publication to trusted main; the IPA stamp and
            # release body identify the actual source revision.
            controller_sha = self.request("GET", "/git/ref/heads/main")["object"]["sha"]
            if not re.fullmatch(r"[0-9a-f]{40}", controller_sha):
                raise ValueError("Invalid controller commit")
            # Main can advance between source approval and the tag lookup. Only a
            # PR build may have a source that differs from its trusted tag target.
            if channel == "main" and controller_sha != source_sha:
                return None
            release = self.request(
                "POST",
                "/releases",
                {
                    "tag_name": tag,
                    "target_commitish": controller_sha,
                    "name": f"{app_id} · {channel} · {identifier['run']}.{identifier['attempt']}",
                    "body": body,
                    "draft": True,
                    "prerelease": True,
                    "make_latest": "false",
                },
            )
        release_id = _verified_release_id(release, tag, body)
        assets = self._listing(f"/releases/{release_id}/assets?per_page=100")
        if len(assets) > 1 or (assets and assets[0].get("name") != "app.ipa"):
            raise ValueError("Unexpected assets in the build release")
        if assets:
            asset = assets[0]
        elif release.get("draft") is True:
            asset = self.request(
                "POST", f"/releases/{release_id}/assets?name=app.ipa", binary=contents
            )
        else:
            raise ValueError("Published release has no IPA; refusing to modify it")
        self._verify_asset(
            asset, size, digest, expected_url, draft=release.get("draft") is True
        )
        if release.get("draft") is True:
            asset_id = asset["id"]
            release = self.request(
                "PATCH",
                f"/releases/{release_id}",
                {"draft": False, "make_latest": "false"},
            )
            if _verified_release_id(release, tag, body) != release_id:
                raise ValueError("Published release identity changed")
            # GitHub assigns drafts an untagged URL. Read the asset again after
            # publication before advertising the canonical installation URL.
            assets = self._listing(f"/releases/{release_id}/assets?per_page=100")
            if len(assets) != 1 or assets[0].get("id") != asset_id:
                raise ValueError("Published release IPA identity changed")
            self._verify_asset(assets[0], size, digest, expected_url, draft=False)
        if release.get("draft") is not False:
            raise ValueError("GitHub did not publish the release")
        return expected_url

    def _verify_asset(self, asset, size, digest, expected_url, *, draft):
        url = asset.get("browser_download_url")
        draft_url = (
            draft
            and isinstance(url, str)
            and re.fullmatch(
                re.escape(f"https://github.com/{self.repository}/releases/download/")
                + r"untagged-[A-Za-z0-9-]+/app\.ipa",
                url,
            )
        )
        if (
            type(asset.get("id")) is not int
            or asset["id"] < 1
            or asset.get("name") != "app.ipa"
            or asset.get("state") != "uploaded"
            or type(asset.get("size")) is not int
            or asset["size"] != size
            or asset.get("digest") != digest
            or not (url == expected_url or draft_url)
        ):
            raise ValueError(
                "Release IPA verification failed; inspect the release before retrying"
            )
