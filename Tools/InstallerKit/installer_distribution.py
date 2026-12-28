"""Select app channels and reject stale or conflicted CI publications."""

import argparse
from dataclasses import dataclass
from functools import cache
from http.client import HTTPException
import json
import os
from pathlib import Path
import re
import sys
from typing import Optional
from urllib.error import URLError
import zipfile

from Tools.InstallerKit.catalog_manager import retirement_channels
from Tools.InstallerKit.catalog_writer import retire_pull_request
from Tools.InstallerKit.distribution_checks import (
    approved_state,
    event_plan,
    source_available,
)
from Tools.InstallerKit.distribution_policy import (
    Publication,
    Retirement,
    completion_plan,
)
from Tools.InstallerKit.github_api import github_fetch
from Tools.InstallerKit.github_catalog import GitHubUpdateFeed
from Tools.InstallerKit.github_releases import GitHubReleases
from Tools.InstallerKit.installer_apps import enabled_apps, load_app
from Tools.InstallerKit.publication import CheckedBuild, check_build


@dataclass(frozen=True)
class DistributionResult:
    summary: str
    receipt: Optional[dict]


def finish_publication(build: CheckedBuild, fetch, service) -> DistributionResult:
    receipt = build.publish_if_approved(fetch, service)
    if receipt is None:
        return changed_source()
    return DistributionResult(
        f"[{build.plan.channel}: install {build.app.name}]({build.page_url})\n\n"
        f"Available after the Pages deployment succeeds.\n\nCommit: `{build.plan.sha}`",
        receipt,
    )


def finish_retirement(plan: Retirement, app, repository, fetch, *, run, attempt):
    if approved_state(plan, repository, fetch) is None:
        return changed_source()
    return DistributionResult(
        f"Selected {plan.channel} for retirement in the next Pages deployment. Historical GitHub releases remain available.",
        {
            "action": "retire",
            "appID": app.id,
            "channel": plan.channel,
            "run": run,
            "attempt": attempt,
        },
    )


def changed_source():
    return DistributionResult(
        "Skipped: the branch, label, or pull request state changed.", None
    )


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


def plan_distribution(args, plan, attempt):
    selected = []
    blocked = []
    if approved_state(plan, args.repository, github_fetch) is None:
        plan = None
    if isinstance(plan, Retirement) and not args.app:
        feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
        catalog = feed.load_for_deployment().catalog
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
                available = source_available(
                    app.source_directory, plan.sha, args.repository, fetch_tree
                )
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
                selected.append(app.id)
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
                feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
                retire_pull_request(plan, feed, github_fetch, retry=attempt > 1)
                return 0
            output = plan_distribution(args, plan, attempt)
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
                controller_sha=args.sha,
                source_sha=args.source_sha,
            )
            if isinstance(plan, Publication):
                if args.receipt is None:
                    raise ValueError(
                        "Publication requires a receipt, run, attempt, and feed URL"
                    )
                if args.ipa is None:
                    raise ValueError("An IPA is required for publication")
                token = os.environ.get("GH_TOKEN", "")

                def load_catalog():
                    return GitHubUpdateFeed(args.repository, token).load()[0]

                build = check_build(
                    args.ipa,
                    app,
                    plan,
                    repository=args.repository,
                    run=args.run,
                    attempt=args.attempt,
                    feed_url=args.feed_url,
                    load_catalog=load_catalog,
                )
                if build is None:
                    print("Skipped: this channel already has a newer published build.")
                    return 0
                result = finish_publication(
                    build, github_fetch, GitHubReleases(build.repository, token)
                )
            elif isinstance(plan, Retirement):
                result = finish_retirement(
                    plan,
                    app,
                    args.repository,
                    github_fetch,
                    run=args.run,
                    attempt=args.attempt,
                )
            else:
                result = DistributionResult("No distribution change.", None)
            if args.receipt and result.receipt is not None:
                args.receipt.write_text(json.dumps(result.receipt))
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
