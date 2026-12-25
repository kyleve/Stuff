"""Publish the shared installer catalog after GitHub publishes a verified signed build."""

import argparse
import base64
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from urllib.error import HTTPError
from urllib.request import Request

from Tools.InstallerKit.catalog_manager import (
    ClearPreparing,
    apply_change,
    latest_release,
    retire_pr,
)
from Tools.InstallerKit.git_history import changes_since
from Tools.InstallerKit.distribution_checks import approved_state, observe
from Tools.InstallerKit.distribution_policy import (
    Publication,
    Retirement,
    matches_source,
)
from Tools.InstallerKit.github_api import API_VERSION, github_fetch, request_json
from Tools.InstallerKit.installer_installation import (
    validate_pull_request_title,
    validate_release,
)
from Tools.InstallerKit.installer_apps import load_app
from Tools.InstallerKit.Catalog.src.installer_catalog.catalog import (
    BuildStatus,
    read_catalog,
)


BRANCH = "installer-update-feed"
FILE = "updates.json"


def build_id(run, attempt):
    if (
        not str(run).isdigit()
        or not str(attempt).isdigit()
        or int(run) < 1
        or int(attempt) < 1
    ):
        raise ValueError("A positive GitHub run ID and attempt are required")
    return {"run": int(run), "attempt": int(attempt)}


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

    def save(self, app, channel, propose):
        def update(catalog):
            previous = latest_release(catalog, app.id, channel)
            change = propose(previous)
            if change is None:
                return None
            return apply_change(catalog, app.metadata, channel, change)

        self.ensure_branch()
        return self._update(f"Update {app.id} channel {channel}", update)

    def retire(self, number, fetch, *, retry=False):
        if type(number) is not int or number < 1:
            raise ValueError("Expected a PR number")
        plan = Retirement(number)

        def update(catalog):
            if approved_state(plan, self.repository, fetch) is None:
                return None
            return retire_pr(catalog, plan, retry=retry)

        if self._update(f"Retire {plan.channel}", update):
            self.deploy()

    def _update(self, message, update):
        for _ in range(5):
            catalog, revision = self.load()
            updated = update(catalog)
            if updated is None:
                return False
            if updated == catalog:
                return True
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
    app = load_app(receipt["appID"])
    channel = receipt["channel"]
    if not re.fullmatch(r"main|pr-[1-9][0-9]*", channel):
        raise ValueError("Invalid distribution channel")
    number = None if channel == "main" else int(channel[3:])
    if receipt["action"] == "publish":
        plan = Publication(receipt["sha"], number)
        identifier = build_id(receipt["run"], receipt["attempt"])
        if not re.fullmatch(r"[0-9a-f]{40}", plan.sha):
            raise ValueError("Invalid published commit")
        validate_release(
            {**receipt, "id": identifier}, feed.repository, app.id, channel, feed_url
        )

        def make_release(previous):
            approved = approved_state(plan, feed.repository, fetch)
            if approved is None:
                return None
            title = {}
            if number is not None:
                title["pullRequestTitle"] = validate_pull_request_title(
                    approved["title"]
                )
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
                **changes_since(previous["sha"] if previous else None, plan.sha, run),
            }
    elif receipt["action"] == "retire" and number is not None:
        plan = Retirement(number)

        def make_release(_):
            return (
                plan
                if approved_state(plan, feed.repository, fetch) is not None
                else None
            )
    else:
        raise ValueError("Invalid publication receipt")
    if feed.save(app, channel, make_release):
        feed.deploy()


def publish_status(app_id, channel, status, feed, fetch):
    """Expose progress without granting installability or weakening archive checks."""
    app = load_app(app_id)
    status.metadata()
    if not re.fullmatch(r"main|pr-[1-9][0-9]*", channel):
        raise ValueError("Invalid distribution channel")
    plan = Publication(status.sha, None if channel == "main" else int(channel[3:]))

    def progress(_):
        current = observe(plan, feed.repository, fetch)
        return status if matches_source(plan, feed.repository, current) else None

    if feed.save(app, channel, progress):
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
        if args.receipt and not args.receipt.exists():
            print("No publication receipt; update catalog unchanged.")
            return 0
        feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
        if args.clear_superseded:
            clearing = ClearPreparing(build_id(args.run, args.attempt), args.sha)
            plan = Publication(args.sha, None)

            def clear(_):
                if approved_state(plan, args.repository, github_fetch) is None:
                    return clearing
                return None

            if feed.save(load_app(args.app), args.channel, clear):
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
