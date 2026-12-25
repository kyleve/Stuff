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
from typing import Optional
from urllib.error import URLError
import zipfile

from Tools.InstallerKit.distribution_checks import (
    approved_state,
    event_plan,
    source_available,
)
from Tools.InstallerKit.distribution_policy import (
    Plan,
    Publication,
    Retirement,
    completion_plan,
)
from Tools.InstallerKit.github_api import github_fetch
from Tools.InstallerKit.github_releases import GitHubReleases
from Tools.InstallerKit.installer_apps import enabled_apps, load_app
from Tools.InstallerKit.installer_installation import (
    manifest_url,
    site_url,
    validate_build_details,
    validate_bundle_version,
)


@dataclass(frozen=True)
class DistributionResult:
    summary: str
    receipt: Optional[dict]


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
    if approved_state(plan, repository, fetch) is None:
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
    from Tools.InstallerKit.installer_update_feed import (
        GitHubUpdateFeed,
        retirement_channels,
    )

    selected = []
    blocked = []
    if approved_state(plan, args.repository, github_fetch) is None:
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
                from Tools.InstallerKit.installer_update_feed import GitHubUpdateFeed

                feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
                if not isinstance(plan, Retirement):
                    raise ValueError("Retirement requires an ineligible PR")
                feed.retire(plan.pull_request, github_fetch, retry=attempt > 1)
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
                args.sha,
                args.source_sha,
            )
            identifier = None
            if args.receipt and isinstance(plan, Publication):
                if args.ipa is None:
                    raise ValueError("An IPA is required for publication")
                from Tools.InstallerKit.installer_update_feed import (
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
