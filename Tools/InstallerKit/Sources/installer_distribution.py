"""Select app channels and reject stale or conflicted CI publications."""

import argparse
from dataclasses import dataclass
from functools import cache
from http.client import HTTPException
import json
import os
from pathlib import Path
import plistlib
import re
import sys
import time
from typing import Optional, Union
from urllib.error import URLError
from urllib.request import Request
import zipfile

from Tools.InstallerKit.Sources.github_api import API_VERSION, request_json
from Tools.InstallerKit.Sources.github_releases import GitHubReleases
from Tools.InstallerKit.Sources.installer_apps import enabled_apps, load_app
from Tools.InstallerKit.Sources.installer_installation import (
    manifest_url,
    site_url,
    validate_build_details,
    validate_bundle_version,
    validate_channel,
)
from Tools.repository import repository_root


LABEL = "installable"


@dataclass(frozen=True)
class Publication:
    sha: str
    pull_request: Optional[int]

    @property
    def channel(self):
        return f"pr-{self.pull_request}" if self.pull_request else "main"


@dataclass(frozen=True)
class Retirement:
    pull_request: int

    @property
    def channel(self):
        return f"pr-{self.pull_request}"


Plan = Optional[Union[Publication, Retirement]]


@dataclass(frozen=True)
class DistributionResult:
    summary: str
    receipt: Optional[dict]


def eligible(pr: dict, repository: str) -> bool:
    return (
        pr["state"] == "open"
        and pr["head"]["repo"] is not None
        and pr["head"]["repo"]["full_name"] == repository
        and pr["base"]["repo"]["full_name"] == repository
        and any(label["name"] == LABEL for label in pr["labels"])
    )


def select_plan(
    event_name: str, event: dict, repository: str, ref: str, sha: str
) -> Plan:
    if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository):
        raise ValueError("Invalid GitHub repository")
    if event["repository"]["full_name"] != repository:
        return None
    if event_name in ("push", "workflow_dispatch"):
        if ref != "refs/heads/main" or event.get("deleted") is True:
            return None
        revision = event["after"] if event_name == "push" else sha
        if not re.fullmatch(r"[0-9a-f]{40}", revision):
            raise ValueError("Invalid main commit SHA")
        return Publication(revision, None)
    if event_name != "pull_request_target":
        return None
    if event["action"] not in (
        "opened",
        "reopened",
        "synchronize",
        "labeled",
        "unlabeled",
        "closed",
    ):
        return None
    pr = event["pull_request"]
    if pr["head"]["repo"] is None or pr["head"]["repo"]["full_name"] != repository:
        return None
    number = event["number"]
    if not isinstance(number, int) or isinstance(number, bool) or number < 1:
        raise ValueError("Invalid pull request number")
    # Check the PR's full label set even when another label caused the event.
    if not eligible(pr, repository):
        return Retirement(number)
    revision = pr["head"]["sha"]
    if not re.fullmatch(r"[0-9a-f]{40}", revision):
        raise ValueError("Invalid pull request commit SHA")
    return Publication(revision, number)


def is_current(plan: Plan, repository: str, fetch) -> bool:
    if plan is None:
        return False
    if isinstance(plan, Publication) and plan.pull_request is None:
        head = fetch(f"repos/{repository}/git/ref/heads/main")["object"]["sha"]
        if not isinstance(head, str) or not re.fullmatch(r"[0-9a-f]{40}", head):
            raise ValueError("GitHub returned an invalid main commit SHA")
        return head == plan.sha
    # GitHub computes mergeability asynchronously. Retry delays total 30
    # seconds; recheck identity/eligibility after every wait.
    for delay in (0, 2, 4, 8, 16):
        if delay:
            time.sleep(delay)
        pr = fetch(f"repos/{repository}/pulls/{plan.pull_request}")
        if isinstance(plan, Retirement):
            return not eligible(pr, repository)
        if not eligible(pr, repository) or pr["head"]["sha"] != plan.sha:
            return False
        if pr["mergeable"] is True:
            return True
        if pr["mergeable"] is False:
            raise ValueError(
                f"PR #{plan.pull_request} has merge conflicts. Resolve the conflicts and push again."
            )
        if pr["mergeable"] is not None:
            raise ValueError("GitHub returned an invalid mergeability status")
    raise ValueError(
        f"GitHub has not finished checking merge conflicts for PR #{plan.pull_request}. Rerun this workflow."
    )


def github_fetch(path: str):
    token = os.environ.get("GH_TOKEN", "")
    if not token:
        raise ValueError("GH_TOKEN is required to check the current branch and label")
    return request_json(
        Request(
            f"https://api.github.com/{path}",
            headers={
                "Authorization": f"Bearer {token}",
                "Accept": "application/vnd.github+json",
                "X-GitHub-Api-Version": API_VERSION,
            },
        )
    )


def validate_ipa(path: Path, plan: Publication, app) -> None:
    with zipfile.ZipFile(path) as archive:
        info = plistlib.loads(archive.read(f"{app.bundle_path}/Info.plist"))
        expected = {
            **app.required_info,
            "CFBundleIdentifier": app.bundle_identifier,
            "InstallerAppID": app.id,
            "InstallerGitStatus": "clean",
            "InstallerGitSHA": plan.sha,
        }
        for key, value in expected.items():
            if info.get(key) != value:
                raise ValueError(f"IPA {key} does not match the registered app build")
        for bundle in app.signed_bundles:
            for resource in (
                "embedded.mobileprovision",
                "_CodeSignature/CodeResources",
            ):
                if not archive.getinfo(f"{bundle}/{resource}").file_size:
                    raise ValueError(f"IPA has no signing resource for {bundle}")


def finish(
    plan: Plan,
    repository: str,
    ipa: Optional[Path],
    fetch,
    service,
    identifier,
    feed_url,
    app,
) -> DistributionResult:
    if plan is None:
        return DistributionResult("No distribution change.", None)
    if isinstance(plan, Publication):
        if ipa is None:
            raise ValueError("An IPA is required for publication")
        validate_ipa(ipa, plan, app)
        url = manifest_url(feed_url, app.id, plan.channel, identifier)
        with zipfile.ZipFile(ipa) as archive:
            info = plistlib.loads(archive.read(f"{app.bundle_path}/Info.plist"))
        version = validate_bundle_version(info.get("CFBundleVersion"))
        details = validate_build_details(
            {
                "version": info.get("CFBundleShortVersionString"),
                "minimumOSVersion": info.get("MinimumOSVersion"),
                "sizeBytes": ipa.stat().st_size,
            }
        )
    # Recheck before upload or issuing a retirement receipt. The feed publisher
    # checks again before saving the catalog. Each channel is serialized.
    if not is_current(plan, repository, fetch):
        return DistributionResult(
            "Skipped: the branch, label, or pull request state changed.", None
        )
    if isinstance(plan, Retirement):
        return DistributionResult(
            f"Selected {plan.channel} for retirement in the next Pages deployment. Historical GitHub releases remain available.",
            {"action": "retire", "appID": app.id, "channel": plan.channel},
        )
    ipa_url = service.publish(
        ipa, app.id, plan.channel, identifier, plan.sha, f"{app.name} — {plan.channel}"
    )
    page_url = site_url(feed_url) + f"apps/{app.id}/{plan.channel}/"
    return DistributionResult(
        f"[{plan.channel}: install {app.name}]({page_url})\n\n"
        f"Available after the Pages deployment succeeds.\n\nCommit: `{plan.sha}`",
        {
            "action": "publish",
            "appID": app.id,
            "channel": plan.channel,
            "sha": plan.sha,
            "manifestURL": url,
            "ipaURL": ipa_url,
            "bundleVersion": version,
            "buildDetails": details,
        },
    )


def manual_pr_number(event_name, event):
    number = (
        (event.get("inputs") or {}).get("pull_request", "")
        if event_name == "workflow_dispatch"
        else ""
    )
    if number == "":
        return None
    if not isinstance(number, str) or not re.fullmatch(r"[1-9][0-9]*", number):
        raise ValueError("Manual PR number must be a positive integer")
    return int(number)


def event_plan(event_name, event, repository, ref, sha, fetch):
    """Manual PR requests resolve live source while retaining the installable-label gate."""
    number = manual_pr_number(event_name, event)
    if number is None:
        return select_plan(event_name, event, repository, ref, sha)
    # Validate repository/ref before using a user-supplied number in an API request.
    if select_plan(event_name, event, repository, ref, sha) is None:
        return None
    pr = fetch(f"repos/{repository}/pulls/{number}")
    if not eligible(pr, repository):
        raise ValueError(
            "Manual PR publication requires an open same-repository PR labeled installable"
        )
    return select_plan(
        "pull_request_target",
        {
            "repository": event["repository"],
            "number": number,
            "action": "synchronize",
            "pull_request": pr,
        },
        repository,
        ref,
        sha,
    )


def completion_plan(event_name, event, repository, ref, sha, source_sha):
    """Retain the planned source; finish checks live eligibility without replacing its identity."""
    number = manual_pr_number(event_name, event)
    selected = select_plan(event_name, event, repository, ref, sha)
    if number is None:
        if (
            isinstance(selected, Publication)
            and source_sha is not None
            and source_sha != selected.sha
        ):
            raise ValueError("Planned source SHA does not match the event")
        return selected
    if selected is None:
        return None
    if not isinstance(source_sha, str) or not re.fullmatch(r"[0-9a-f]{40}", source_sha):
        raise ValueError("Manual PR completion requires the exact planned --source-sha")
    return Publication(source_sha, number)


def source_available(app, plan, repository, fetch):
    """A registered app may exist only on an installable branch before its first merge."""
    if not isinstance(plan, Publication) or app.source_directory is None:
        return True
    revision = plan.sha
    parts = app.source_directory.split("/")
    for index, name in enumerate(parts):
        tree = fetch(f"repos/{repository}/git/trees/{revision}")
        if tree.get("truncated") is not False or not isinstance(tree.get("tree"), list):
            raise ValueError("Could not determine app source availability")
        item = next((entry for entry in tree["tree"] if entry["path"] == name), None)
        if item is None:
            return False
        if item["type"] != "tree":
            raise ValueError("Registered app source must contain only directories")
        if index + 1 < len(parts):
            revision = item.get("sha", "")
            if not re.fullmatch(r"[0-9a-f]{40}", revision):
                raise ValueError("Missing app source tree revision")
    return True


def affected_apps(apps, event, repository, sha):
    """Filter only normal main pushes with a verified, current release."""
    from Tools.InstallerKit.Sources.installer_update_feed import (
        GitHubUpdateFeed,
        app_in,
        channel_in,
    )

    if not apps or event.get("forced") is not False or event.get("after") != sha:
        return apps
    try:
        # Local PR setup and manual publication need no SwiftPM or CI tooling.
        from Tools.InstallerKit.Sources.installer_dependencies import (
            ArchiveDependencies,
        )

        graph = ArchiveDependencies(repository_root(__file__), sha)
        catalog, _ = GitHubUpdateFeed(repository, os.environ["GH_TOKEN"]).load()
        feed_url = os.environ["INSTALLER_FEED_URL"]
    except (
        ImportError,
        OSError,
        ValueError,
        KeyError,
        TypeError,
        AttributeError,
        HTTPException,
    ) as error:
        print(
            f"Cannot verify changes since the last release ({type(error).__name__}). Keeping the archive.",
            file=sys.stderr,
        )
        return apps

    selected = []
    for app in apps:
        published = app_in(catalog, app.id)
        channel = channel_in(catalog, app.id, "main")
        if (
            channel
            and published["bundleIdentifier"] == app.bundle_identifier
            and channel.get("active") is True
            and "buildStatus" not in channel
        ):
            try:
                validate_channel(app.id, channel, repository, feed_url)
                released = channel["releases"][0]["sha"]
                if graph.unaffected(app.id, event.get("before"), released):
                    print(
                        f"Skipping {app.id}: no archive inputs changed since {released}.",
                        file=sys.stderr,
                    )
                    continue
            except (
                KeyError,
                IndexError,
                TypeError,
                ValueError,
                AttributeError,
            ) as error:
                print(
                    f"Cannot verify {app.id} release ({type(error).__name__}). Keeping the archive.",
                    file=sys.stderr,
                )
        selected.append(app)
    return selected


def missed_retirement(repository, fetch, run, attempt):
    # Old catalogs contain empty placeholders even for never-installable PRs.
    # Only a failed retirement from this run can owe Pages a dispatch.
    if not re.fullmatch(r"[1-9][0-9]*", run):
        raise ValueError("Expected a workflow run ID")
    for previous in range(attempt - 1, 0, -1):
        result = fetch(
            f"repos/{repository}/actions/runs/{run}/attempts/{previous}/jobs?per_page=100"
        )
        for job in result["jobs"]:
            if job["name"] == "retire" and job["conclusion"] != "skipped":
                return job["conclusion"] != "success"
    return False


def plan_distribution(args, event, plan, attempt):
    from Tools.InstallerKit.Sources.installer_update_feed import (
        GitHubUpdateFeed,
        retirement_channels,
    )

    selected = []
    blocked = []
    if not is_current(plan, args.repository, github_fetch):
        plan = None
    if isinstance(plan, Retirement) and not args.app:
        feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
        catalog = feed.load_for_deployment()
        if not any(retirement_channels(catalog, plan.channel)):
            recover = (
                attempt > 1
                and any(retirement_channels(catalog, plan.channel, retry=True))
                and missed_retirement(
                    args.repository, github_fetch, os.environ["GITHUB_RUN_ID"], attempt
                )
            )
            if not recover:
                plan = None
    if isinstance(plan, Publication):
        apps = (
            [args.app]
            if args.app
            else enabled_apps(json.loads(os.environ["INSTALLER_VARIABLES"]))
        )
        # A tree SHA is immutable. App registrations often share a prefix.
        fetch_tree = cache(github_fetch)
        for app_id in apps:
            app = load_app(app_id)
            try:
                available = source_available(app, plan, args.repository, fetch_tree)
            except (
                OSError,
                HTTPException,
                ValueError,
                KeyError,
                TypeError,
                AttributeError,
            ) as error:
                if args.app:
                    raise
                # A broken registration or tree lookup must not block a sibling.
                print(
                    f"Cannot verify source for {app.id} ({type(error).__name__}).",
                    file=sys.stderr,
                )
                blocked.append(app.id)
                continue
            if not available:
                print(
                    f"Skipping {app.id}: source directory is absent at the selected commit.",
                    file=sys.stderr,
                )
            else:
                selected.append(app)
        if args.event_name == "push":
            selected = affected_apps(selected, event, args.repository, args.sha)
        selected = [app.id for app in selected]
        if not selected:
            plan = None
    action = "publish" if selected else "retire" if plan else "skip"
    output = (
        f"action={action}\nsha={plan.sha if selected else ''}\n"
        f"channel={plan.channel if plan else ''}\n"
    )
    # In-flight per-app controllers on main still consume the original outputs.
    if not args.app:
        output += f"apps={json.dumps(selected, separators=(',', ':'))}\n"
    if blocked:
        output += f"blocked={' '.join(blocked)}\n"
    return output


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("plan", "retire", "finish"))
    parser.add_argument("--app")
    parser.add_argument("--event", type=Path, required=True)
    parser.add_argument("--event-name", required=True)
    parser.add_argument("--repository", required=True)
    parser.add_argument("--ref", required=True)
    parser.add_argument("--sha", required=True)
    parser.add_argument(
        "--source-sha",
        help="Source SHA emitted by plan; required for manual PR completion",
    )
    parser.add_argument("--output", type=Path)
    parser.add_argument("--ipa", type=Path)
    parser.add_argument("--receipt", type=Path)
    parser.add_argument("--run")
    parser.add_argument("--attempt")
    parser.add_argument("--feed-url")
    args = parser.parse_args(argv)
    if args.command == "finish" and not args.app:
        parser.error("finish requires --app")
    if args.command != "finish" and args.source_sha is not None:
        parser.error("--source-sha is only valid for finish")
    try:
        event = json.loads(args.event.read_text())
        if args.command in ("plan", "retire"):
            plan = event_plan(
                args.event_name,
                event,
                args.repository,
                args.ref,
                args.sha,
                github_fetch,
            )
            attempt = int(os.environ.get("GITHUB_RUN_ATTEMPT", "1"))
            if args.command == "retire":
                from Tools.InstallerKit.Sources.installer_update_feed import (
                    GitHubUpdateFeed,
                )

                feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
                if not isinstance(plan, Retirement):
                    raise ValueError("Retirement requires an ineligible PR")
                feed.retire(plan.pull_request, github_fetch, retry=attempt > 1)
                return 0
            output = plan_distribution(args, event, plan, attempt)
            if args.output:
                with args.output.open("a") as destination:
                    destination.write(output)
            print(output, end="")
        else:
            app = load_app(args.app)
            plan = completion_plan(
                args.event_name,
                event,
                args.repository,
                args.ref,
                args.sha,
                args.source_sha,
            )
            identifier = None
            if args.receipt and isinstance(plan, Publication):
                if args.ipa is None:
                    raise ValueError("An IPA is required for publication")
                from Tools.InstallerKit.Sources.installer_update_feed import (
                    GitHubUpdateFeed,
                    build_id,
                    build_order,
                    channel_in,
                )

                identifier = build_id(args.run, args.attempt)
                with zipfile.ZipFile(args.ipa) as archive:
                    info = plistlib.loads(archive.read(f"{app.bundle_path}/Info.plist"))
                for key, value in {
                    "InstallerAppID": app.id,
                    "InstallerRepositoryURL": f"https://github.com/{args.repository}",
                    "InstallerChannel": plan.channel,
                    "InstallerRun": args.run,
                    "InstallerAttempt": args.attempt,
                    "InstallerGitSHA": plan.sha,
                    "InstallerFeedURL": args.feed_url,
                }.items():
                    if not value or info.get(key) != value:
                        raise ValueError(
                            f"IPA {key} does not match this distribution run"
                        )
                feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
                catalog, _ = feed.load()
                channel = channel_in(catalog, app.id, plan.channel)
                if (
                    channel
                    and channel["releases"]
                    and build_order(channel["releases"][0]["id"])
                    > build_order(identifier)
                ):
                    print("Skipped: this channel already has a newer published build.")
                    return 0
            if isinstance(plan, Publication) and identifier is None:
                raise ValueError(
                    "Publication requires a receipt, run, attempt, and feed URL"
                )
            service = (
                GitHubReleases(args.repository, os.environ.get("GH_TOKEN", ""))
                if isinstance(plan, Publication)
                else None
            )
            result = finish(
                plan,
                args.repository,
                args.ipa,
                github_fetch,
                service,
                identifier,
                args.feed_url,
                app,
            )
            if args.receipt and result.receipt is not None:
                args.receipt.write_text(
                    json.dumps(
                        {**result.receipt, "run": args.run, "attempt": args.attempt}
                    )
                )
            print(result.summary)
            if args.output:
                with args.output.open("a") as destination:
                    destination.write(f"{result.summary}\n")
    except (
        OSError,
        ValueError,
        KeyError,
        TypeError,
        URLError,
        zipfile.BadZipFile,
    ) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
