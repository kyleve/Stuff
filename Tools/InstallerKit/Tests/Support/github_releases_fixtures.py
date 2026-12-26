"""Stateful GitHub responses for upload, interrupted publication, and retry tests."""

import base64
import hashlib
import json
from urllib.error import URLError

# The fake server and the client must not share the calculation under test.
TAG = "installer-where-pr-42-12-1"
PUBLISHED_URL = f"https://github.com/fixture/Stuff/releases/download/{TAG}/app.ipa"


class ReleaseServer:
    def __init__(
        self,
        asset_changes=None,
        *,
        tag=TAG,
        stored=None,
        lose_reply=None,
        published_asset_changes=None,
    ):
        self.requests = []
        self.tag = tag
        self.lose_reply = lose_reply
        self.release = stored["release"] if stored else None
        self.assets = stored["assets"] if stored else []
        self.ipa = stored["ipa"] if stored else None
        self.private = False
        self.fail_upload = False
        self.fail_publish = False
        self.asset_changes = asset_changes or {}
        self.published_asset_changes = published_asset_changes or {}
        self.published_release_changes = {}

    def snapshot(self):
        """Only what a new publisher could find on GitHub survives the job."""
        return {"release": self.release, "assets": self.assets, "ipa": self.ipa}

    @property
    def writes(self):
        return [
            f"{request.method} {request.selector.removeprefix('/repos/fixture/Stuff')}"
            for request in self.requests
            if request.method != "GET"
        ]

    def __call__(self, request, allow_missing=False):
        self.requests.append(request)
        path = request.full_url.split("/repos/fixture/Stuff", 1)[1]
        response = self._respond(request, path, allow_missing)
        # The remote write succeeded, but the response never reached this job.
        if f"{request.method} {path}" == self.lose_reply:
            raise URLError("lost release reply")
        return response

    def _respond(self, request, path, allow_missing):
        if path == "":
            return {
                "private": self.private,
                "visibility": "private" if self.private else "public",
            }
        if path == "/git/ref/heads/main":
            return {"object": {"sha": "b" * 40}}
        if path == f"/releases/tags/{self.tag}" and request.method == "GET":
            if self.release and not self.release["draft"]:
                return self.release
            if not allow_missing:
                raise ValueError("api.github.com: HTTP 404")
            return None
        if path.startswith("/releases?per_page="):
            return [self.release] if self.release else []
        if path == "/releases" and request.method == "POST":
            self.release = {**json.loads(request.data), "id": 123}
            return self.release
        if path == "/releases/123/assets?per_page=100":
            return self.assets
        if path == "/releases/123/assets?name=app.ipa" and request.method == "POST":
            assert request.host == "uploads.github.com"
            if self.fail_upload:
                raise ValueError("upload failed")
            asset = {
                "id": 456,
                "name": "app.ipa",
                "size": len(request.data),
                "state": "uploaded",
                "digest": "sha256:" + hashlib.sha256(request.data).hexdigest(),
                "browser_download_url": "https://github.com/fixture/Stuff/releases/download/untagged-draft/app.ipa",
                **self.asset_changes,
            }
            self.ipa = base64.b64encode(request.data).decode("ascii")
            self.assets = [asset]
            return asset
        if path == "/releases/123" and request.method == "PATCH":
            if self.fail_publish:
                raise ValueError("publication interrupted")
            self.release.update(json.loads(request.data))
            self.release.update(self.published_release_changes)
            self.assets = [
                {
                    **asset,
                    "browser_download_url": f"https://github.com/fixture/Stuff/releases/download/{self.tag}/app.ipa",
                    **self.published_asset_changes,
                }
                for asset in self.assets
            ]
            return self.release
        raise AssertionError(f"Unexpected request: {request.method} {path}")
