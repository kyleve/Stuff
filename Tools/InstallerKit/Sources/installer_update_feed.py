"""Publish the shared installer catalog after GitHub publishes a verified signed build."""

import argparse
import base64
from copy import deepcopy
from dataclasses import dataclass
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from urllib.error import HTTPError
from urllib.request import Request

from Tools.InstallerKit.Sources.github_api import API_VERSION, request_json
from Tools.InstallerKit.Sources.installer_installation import (
    validate_pull_request_title,
    validate_release,
)
from Tools.InstallerKit.Sources.installer_apps import load_app, validate_metadata
from Tools.InstallerKit.Sources.installer_requests import pr_labels, requested


BRANCH = "installer-update-feed"
FILE = "updates.json"
HISTORY_LIMIT = 100


@dataclass(frozen=True)
class BuildStatus:
    """Progress for one distribution attempt, separate from installable releases."""

    state: str
    identifier: dict
    sha: str

    def metadata(self):
        if (
            self.state not in ("preparing", "failed")
            or not isinstance(self.sha, str)
            or not re.fullmatch(r"[0-9a-f]{40}", self.sha)
        ):
            raise ValueError("Invalid distribution build status")
        if not isinstance(self.identifier, dict) or any(
            type(self.identifier.get(key)) is not int or self.identifier[key] < 1
            for key in ("run", "attempt")
        ):
            raise ValueError("Invalid distribution build identity")
        return {"state": self.state, "id": self.identifier, "sha": self.sha}

    @classmethod
    def read(cls, value):
        if not isinstance(value, dict):
            raise ValueError("Distribution build status must be an object")
        status = cls(value["state"], value["id"], value["sha"])
        status.metadata()
        return status


@dataclass(frozen=True)
class ClearPreparing:
    identifier: dict
    sha: str

    def __post_init__(self):
        BuildStatus("preparing", self.identifier, self.sha).metadata()

    def matches(self, status):
        return (
            status["state"] == "preparing"
            and status["sha"] == self.sha
            and status["id"]["run"] == self.identifier["run"]
            and status["id"]["attempt"] <= self.identifier["attempt"]
        )

    def retry_deployment(self, channel):
        # A previous attempt may have saved the clear before its dispatch failed.
        if self.identifier["attempt"] == 1 or not channel or "buildStatus" in channel:
            return False
        releases = channel["releases"]
        return not releases or build_order(releases[0]["id"]) < build_order(
            self.identifier
        )


def build_id(run, attempt):
    if (
        not str(run).isdigit()
        or not str(attempt).isdigit()
        or int(run) < 1
        or int(attempt) < 1
    ):
        raise ValueError("A positive GitHub run ID and attempt are required")
    return {"run": int(run), "attempt": int(attempt)}


def build_order(value):
    return value["run"], value["attempt"]


def app_in(catalog, app_id):
    return next((app for app in catalog["apps"] if app["id"] == app_id), None)


def channel_in(catalog, app_id, name):
    app = app_in(catalog, app_id)
    return (
        next((channel for channel in app["channels"] if channel["name"] == name), None)
        if app
        else None
    )


def read_catalog(value):
    if value.get("schemaVersion") != 3 or not isinstance(value.get("apps"), list):
        raise ValueError("Unsupported update catalog")
    ids, bundles = set(), set()
    for app in value["apps"]:
        validate_metadata(app)
        if app["id"] in ids or app["bundleIdentifier"] in bundles:
            raise ValueError("Duplicate installer app or bundle identifier")
        ids.add(app["id"])
        bundles.add(app["bundleIdentifier"])
        names = [channel["name"] for channel in app["channels"]]
        if len(names) != len(set(names)):
            raise ValueError("Duplicate update channels")
        for channel in app["channels"]:
            if "buildStatus" in channel:
                BuildStatus.read(channel["buildStatus"])
    return value


def retirement_channels(catalog, name, labels, *, retry=False):
    # Removed or disabled apps can still have a live PR page or pending status.
    # On a workflow retry the write may have succeeded but dispatch failed.
    for app in catalog["apps"]:
        if requested(labels, app["id"]):
            continue
        for channel in app["channels"]:
            if channel["name"] == name and (
                channel["active"] or "buildStatus" in channel or retry
            ):
                yield channel


def apply_change(catalog, app, channel, release):
    """Merge one channel without replacing unrelated concurrent publications."""
    result = deepcopy(read_catalog(catalog))
    if isinstance(release, ClearPreparing):
        current = channel_in(result, app.id, channel)
        if (
            current
            and "buildStatus" in current
            and release.matches(current["buildStatus"])
        ):
            del current["buildStatus"]
        return result
    current_app = app_in(result, app.id)
    if current_app is None:
        current_app = {**app.metadata, "channels": []}
        result["apps"].append(current_app)
    elif current_app["bundleIdentifier"] != app.bundle_identifier:
        raise ValueError("An installer app ID cannot change its bundle identifier")
    current_app["name"] = app.name
    current = channel_in(result, app.id, channel)
    if current is None:
        if release is None:
            # A retired channel must not create a new entry. Still reject ID reuse.
            read_catalog(result)
            return catalog
        current = {"name": channel, "active": False, "releases": []}
        current_app["channels"].append(current)
    status = current.get("buildStatus")
    if isinstance(release, BuildStatus):
        metadata = release.metadata()
        order = build_order(release.identifier)
        if current["releases"] and order <= build_order(current["releases"][0]["id"]):
            return result
        if status and (
            order < build_order(status["id"])
            or (order == build_order(status["id"]) and status["state"] == "failed")
        ):
            return result
        current["buildStatus"] = metadata
    elif release is None:
        current["active"] = False
        current.pop("buildStatus", None)
    else:
        releases = current["releases"]
        if releases and build_order(release["id"]) <= build_order(releases[0]["id"]):
            return result
        current["active"] = True
        current["releases"] = [release] + releases[: HISTORY_LIMIT - 1]
        if status and build_order(status["id"]) <= build_order(release["id"]):
            current.pop("buildStatus")
    current_app["channels"].sort(key=lambda item: item["name"])
    result["apps"].sort(key=lambda item: item["id"])
    return read_catalog(result)


def changes_since(previous, sha, run=subprocess.run):
    """Keep all incoming commits; mark rebases and unavailable ancestry explicitly."""
    if previous is None:
        return {"baseSHA": None, "historyChanged": False, "commits": []}
    base = previous["sha"]
    available = (
        run(
            ["git", "cat-file", "-e", f"{base}^{{commit}}"], capture_output=True
        ).returncode
        == 0
    )
    if not available:
        available = (
            run(["git", "fetch", "origin", base], capture_output=True).returncode == 0
        )
    if not available:
        return {"baseSHA": None, "historyChanged": True, "commits": []}
    ancestry = run(
        ["git", "merge-base", "--is-ancestor", base, sha], capture_output=True
    )
    if ancestry.returncode not in (0, 1):
        raise ValueError("Could not check update ancestry")
    history = run(
        ["git", "log", "--format=%H%x00%s", f"{base}..{sha}"],
        capture_output=True,
        text=True,
        check=True,
    )
    commits = []
    for line in history.stdout.splitlines():
        commit_sha, subject = line.split("\0", 1)
        commits.append({"sha": commit_sha, "subject": subject})
    return {
        "baseSHA": base,
        "historyChanged": ancestry.returncode == 1,
        "commits": commits,
    }


class GitHubUpdateFeed:
    """CAS writes preserve other channels; deployment always reads the latest catalog."""

    def __init__(self, repository, token, transport=request_json):
        if (
            not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository)
            or not token
        ):
            raise ValueError(
                "GitHub repository and token are required for the update feed"
            )
        self.repository = repository
        self.token = token
        self.transport = transport

    def request(self, method, path, value=None, allow_missing=False):
        request = Request(
            f"https://api.github.com/repos/{self.repository}/{path}",
            method=method,
            data=json.dumps(value).encode() if value is not None else None,
            headers={
                "Authorization": f"Bearer {self.token}",
                "Accept": "application/vnd.github+json",
                "Content-Type": "application/json",
                "X-GitHub-Api-Version": API_VERSION,
            },
        )
        return self.transport(request, allow_missing=allow_missing)

    def load(self):
        response = self.request(
            "GET", f"contents/{FILE}?ref={BRANCH}", allow_missing=True
        )
        if response is None:
            return {"schemaVersion": 3, "apps": []}, None
        if response.get("encoding") != "base64":
            raise ValueError(
                "Update catalog exceeds the GitHub Contents API size limit"
            )
        return read_catalog(
            json.loads(base64.b64decode(response["content"]))
        ), response["sha"]

    def load_for_deployment(self):
        """Use an empty catalog only before the publication branch exists."""
        catalog, revision = self.load()
        if revision is None:
            branch = self.request("GET", f"git/ref/heads/{BRANCH}", allow_missing=True)
            if branch is not None:
                raise ValueError(
                    f"{FILE} is missing from {BRANCH}; restore the catalog before deploying"
                )
        return catalog

    def ensure_branch(self):
        if (
            self.request("GET", f"git/ref/heads/{BRANCH}", allow_missing=True)
            is not None
        ):
            return
        main = self.request("GET", "git/ref/heads/main")["object"]["sha"]
        try:
            self.request(
                "POST", "git/refs", {"ref": f"refs/heads/{BRANCH}", "sha": main}
            )
        except ValueError as error:
            if (
                not isinstance(error.__cause__, HTTPError)
                or error.__cause__.code != 422
            ):
                raise
            # Another channel can create the branch concurrently.
            self.request("GET", f"git/ref/heads/{BRANCH}")

    def save(self, app, channel, make_release, is_current):
        def update(catalog):
            if not is_current():
                return catalog, False
            current = channel_in(catalog, app.id, channel)
            previous = (
                current["releases"][0] if current and current["releases"] else None
            )
            release = make_release(previous)
            updated = apply_change(catalog, app, channel, release)
            retry = (
                release.retry_deployment(current)
                if isinstance(release, ClearPreparing)
                else release is not None or current is not None
            )
            return updated, retry

        self.ensure_branch()
        return self._update(f"Update {app.id} channel {channel}", update)

    def retire(self, number, fetch, *, retry=False):
        from Tools.InstallerKit.Sources.installer_distribution import Retirement

        if type(number) is not int or number < 1:
            raise ValueError("Expected a PR number")
        plan = Retirement(number)

        def update(catalog):
            # A reviewer can restore one request while a concurrent write forces
            # a retry. Recompute the withdrawn apps against each fresh catalog.
            pr = fetch(f"repos/{self.repository}/pulls/{number}")
            labels = pr_labels(pr, self.repository, number)
            updated = deepcopy(catalog)
            deploy = False
            for channel in retirement_channels(
                updated, plan.channel, labels, retry=retry
            ):
                channel["active"] = False
                channel.pop("buildStatus", None)
                deploy = True
            return updated, deploy

        if self._update(f"Retire {plan.channel}", update):
            self.deploy()

    def _update(self, message, update):
        for _ in range(5):
            catalog, revision = self.load()
            updated, deploy_unchanged = update(catalog)
            if updated == catalog:
                return deploy_unchanged
            content = json.dumps(
                updated, ensure_ascii=False, separators=(",", ":")
            ).encode()
            if len(content) > 900_000:
                raise ValueError(
                    "Update catalog is too large; reduce retained history before retrying"
                )
            body = {
                "branch": BRANCH,
                "message": message,
                "content": base64.b64encode(content).decode(),
            }
            if revision is not None:
                body["sha"] = revision
            try:
                self.request("PUT", f"contents/{FILE}", body)
                return True
            except ValueError as error:
                if not isinstance(
                    error.__cause__, HTTPError
                ) or error.__cause__.code not in (409, 422):
                    raise
        raise ValueError("Update catalog changed repeatedly; rerun this workflow")

    def deploy(self):
        self.request(
            "POST", "actions/workflows/installer-pages.yml/dispatches", {"ref": "main"}
        )


def publish_receipt(receipt, feed, fetch, feed_url, run=subprocess.run):
    from Tools.InstallerKit.Sources.installer_distribution import (
        Publication,
        Retirement,
        current_pr,
        is_current,
    )

    app = load_app(receipt["appID"])
    channel = receipt["channel"]
    if not re.fullmatch(r"main|pr-[1-9][0-9]*", channel):
        raise ValueError("Invalid distribution channel")
    number = None if channel == "main" else int(channel[3:])
    title = {}

    def current():
        if not isinstance(plan, Publication) or number is None:
            return is_current(plan, feed.repository, fetch, app.id)
        # Use the same live PR for the label check and title on every retry.
        pr = current_pr(plan, feed.repository, fetch, app.id)
        if pr is None:
            return False
        title["pullRequestTitle"] = validate_pull_request_title(pr["title"])
        return True

    if receipt["action"] == "publish":
        plan = Publication(receipt["sha"], number)
        identifier = build_id(receipt["run"], receipt["attempt"])
        if not re.fullmatch(r"[0-9a-f]{40}", plan.sha):
            raise ValueError("Invalid published commit")
        validate_release(
            {**receipt, "id": identifier}, feed.repository, app.id, channel, feed_url
        )

        def make_release(previous):
            return {
                "id": identifier,
                "sha": plan.sha,
                **title,
                "manifestURL": receipt["manifestURL"],
                "ipaURL": receipt["ipaURL"],
                "bundleVersion": receipt["bundleVersion"],
                **(
                    {"buildDetails": receipt["buildDetails"]}
                    if "buildDetails" in receipt
                    else {}
                ),
                "publishedAt": datetime.now(timezone.utc).strftime(
                    "%Y-%m-%dT%H:%M:%SZ"
                ),
                **changes_since(previous, plan.sha, run),
            }
    elif receipt["action"] == "retire" and number is not None:
        plan = Retirement(number)

        def make_release(_):
            return None
    else:
        raise ValueError("Invalid publication receipt")
    if feed.save(app, channel, make_release, current):
        feed.deploy()


def publish_status(app_id, channel, status, feed, fetch):
    """Expose progress without granting installability or weakening archive checks."""
    app = load_app(app_id)
    status.metadata()
    if not re.fullmatch(r"main|pr-[1-9][0-9]*", channel):
        raise ValueError("Invalid distribution channel")

    def current():
        if channel == "main":
            return (
                fetch(f"repos/{feed.repository}/git/ref/heads/main")["object"]["sha"]
                == status.sha
            )
        number = int(channel[3:])
        pr = fetch(f"repos/{feed.repository}/pulls/{number}")
        return (
            requested(pr_labels(pr, feed.repository, number), app_id)
            and pr["head"]["sha"] == status.sha
        )

    if feed.save(app, channel, lambda _: status, current):
        feed.deploy()


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--receipt", type=Path)
    mode.add_argument("--clear-superseded", action="store_true")
    mode.add_argument("--status", choices=("preparing", "failed"))
    parser.add_argument("--app")
    parser.add_argument("--channel")
    parser.add_argument("--sha")
    parser.add_argument("--run")
    parser.add_argument("--attempt")
    parser.add_argument("--repository", required=True)
    parser.add_argument("--feed-url", required=True)
    args = parser.parse_args(argv)
    if (args.status or args.clear_superseded) and not all(
        (args.app, args.channel, args.sha, args.run, args.attempt)
    ):
        parser.error(
            "Status updates require --app, --channel, --sha, --run, and --attempt"
        )
    if args.clear_superseded and args.channel != "main":
        parser.error("--clear-superseded is only valid for main archives")
    try:
        from Tools.InstallerKit.Sources.installer_distribution import (
            Publication,
            github_fetch,
            is_current,
        )

        if args.receipt and not args.receipt.exists():
            print("No publication receipt; update catalog unchanged.")
            return 0
        feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
        if args.clear_superseded:
            clearing = ClearPreparing(build_id(args.run, args.attempt), args.sha)
            plan = Publication(args.sha, None)
            if feed.save(
                load_app(args.app),
                args.channel,
                lambda _: clearing,
                lambda: not is_current(plan, args.repository, github_fetch, args.app),
            ):
                feed.deploy()
        elif args.status:
            publish_status(
                args.app,
                args.channel,
                BuildStatus(args.status, build_id(args.run, args.attempt), args.sha),
                feed,
                github_fetch,
            )
        else:
            publish_receipt(
                json.loads(args.receipt.read_text()), feed, github_fetch, args.feed_url
            )
    except (
        OSError,
        ValueError,
        KeyError,
        TypeError,
        subprocess.CalledProcessError,
    ) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
