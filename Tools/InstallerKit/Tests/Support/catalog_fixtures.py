"""Small schema-3 inputs for the catalog rules and publication tests."""

import base64
import io
import json
from urllib.error import HTTPError

from Tools.InstallerKit.catalog_manager import Release
from Tools.InstallerKit.installer_installation import asset_url, manifest_url
from Tools.InstallerKit.Tests.Support.where_distribution_fixtures import SHA


APP = {
    "id": "where",
    "name": "Where Dev",
    "bundleIdentifier": "com.stuff.where.development",
}
THROW = {
    "id": "throw",
    "name": "Throw",
    "bundleIdentifier": "com.stuff.throw.development",
}
REPO = "fixture/Stuff"
FEED_URL = "https://fixture.github.io/Stuff/updates.json"


def release(run, sha=SHA, attempt=1, channel="pr-42", *, app_id="where"):
    record = release_record(run, sha, attempt, channel, app_id=app_id)
    history = {key: record.pop(key) for key in ("baseSHA", "historyChanged", "commits")}
    published_at = record.pop("publishedAt")
    return Release(record, published_at, history)


def release_record(run, sha=SHA, attempt=1, channel="pr-42", *, app_id="where"):
    return {
        "id": {"run": run, "attempt": attempt},
        "sha": sha,
        "publishedAt": "2026-10-18T00:00:00Z",
        "manifestURL": manifest_url(
            FEED_URL, app_id, channel, {"run": run, "attempt": attempt}
        ),
        "ipaURL": asset_url(REPO, app_id, channel, {"run": run, "attempt": attempt}),
        "bundleVersion": "1",
        "baseSHA": None,
        "historyChanged": False,
        "commits": [],
    }


def where_catalog(run, attempt=1):
    channel = {
        "name": "pr-42",
        "active": True,
        "releases": [release_record(run, attempt=attempt)],
    }
    return {"schemaVersion": 3, "apps": [{**APP, "channels": [channel]}]}


def empty():
    return {"schemaVersion": 3, "apps": []}


class FeedServer:
    """Simulate the catalog branch and record writes separately from site requests."""

    def __init__(self, catalog):
        self.catalog = catalog
        self.writes = []
        self.dispatches = 0
        self.rejected_write = None

    def __call__(self, request, allow_missing=False):
        repo = f"https://api.github.com/repos/{REPO}/"
        if request.method == "GET":
            assert (
                request.full_url
                == repo + "contents/updates.json?ref=installer-update-feed"
            )
            return {
                "sha": f"{len(self.writes) + 1:040x}",
                "encoding": "base64",
                "content": base64.b64encode(json.dumps(self.catalog).encode()).decode(),
            }
        if request.method == "PUT":
            assert request.full_url == repo + "contents/updates.json"
            body = json.loads(request.data)
            assert body["branch"] == "installer-update-feed"
            assert body["sha"] == f"{len(self.writes) + 1:040x}"
            self.writes.append(json.loads(base64.b64decode(body["content"])))
            if self.rejected_write is not None:
                code, self.catalog = self.rejected_write
                self.rejected_write = None
                with HTTPError(
                    request.full_url, code, "write failed", {}, io.BytesIO()
                ) as error:
                    raise ValueError(f"HTTP {code}") from error
            self.catalog = self.writes[-1]
        else:
            assert request.method == "POST"
            assert (
                request.full_url
                == repo + "actions/workflows/installer-pages.yml/dispatches"
            )
            assert json.loads(request.data) == {"ref": "main"}
            self.dispatches += 1
        return {}


def pull_request(title="Where update", *, sha=SHA):
    return {
        "title": title,
        "state": "open",
        "mergeable": True,
        "labels": [{"name": "installable"}],
        "head": {"sha": sha, "repo": {"full_name": REPO}},
        "base": {"repo": {"full_name": REPO}},
    }


def receipt(run=2, sha=SHA):
    return {
        **release_record(run, sha),
        "action": "publish",
        "appID": "where",
        "channel": "pr-42",
        "run": str(run),
        "attempt": "1",
        "pullRequestTitle": "Stale receipt title",
    }
