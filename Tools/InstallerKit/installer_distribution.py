"""Select app channels and reject stale or conflicted CI publications."""

import argparse
from dataclasses import dataclass
from http.client import HTTPException
import json
import os
from pathlib import Path, PurePosixPath
import plistlib
import re
import subprocess
import sys
import time
from typing import Optional, Union
from urllib.error import URLError
from urllib.request import Request
import zipfile

from Tools.InstallerKit.github_api import API_VERSION, request_json
from Tools.InstallerKit.github_releases import GitHubReleases
from Tools.InstallerKit.installer_apps import enabled_apps, load_app
from Tools.InstallerKit.installer_installation import (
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
    tree = fetch(f"repos/{repository}/git/trees/{plan.sha}")
    if tree.get("truncated") is not False or not isinstance(tree.get("tree"), list):
        raise ValueError("Could not determine app source availability")
    return any(
        item.get("path") == app.source_directory and item.get("type") == "tree"
        for item in tree["tree"]
    )


def ensure_push_history(root, sha):
    # The plan job checks out one commit. The classifier needs ancestry
    # and file modes, but does not need older file contents or LFS assets.
    if (
        subprocess.check_output(
            ["git", "rev-parse", "--is-shallow-repository"], cwd=root, timeout=10
        ).strip()
        == b"true"
    ):
        subprocess.run(
            [
                "git",
                "fetch",
                "--unshallow",
                "--filter=blob:none",
                "--no-tags",
                "origin",
                sha,
            ],
            cwd=root,
            capture_output=True,
            timeout=60,
            check=True,
        )


def subway_only_changes(root, base, sha):
    # Installer setup also imports this module in a checkout without CI tools.
    from Tools.CI.ci_changes import classify_diff, path_inputs, raw_diff
    from Tools.CI.ci_paths import (
        DOCUMENTATION_SUFFIXES,
        INPUT_DIRECTORIES,
        raw_changes,
        regular_modes,
    )

    # Preserve ancestry, declaration and model checks on the entire range.
    decision = classify_diff(root, base, sha, pull_request=False)
    if decision.selection not in {"mosaic", "native"} or decision.tla_specs:
        return False

    # Web tests can consume a guide, even when it has no bearing on signing.
    # Only a real editor change can earn the archive skip. Rendered Markdown
    # and test fixtures still count as inputs to their respective products.
    inputs = []
    for path, modes in raw_changes(raw_diff(root, f"{base}..{sha}")):
        if not regular_modes(modes):
            return False
        file = PurePosixPath(path)
        if file.suffix.lower() in DOCUMENTATION_SUFFIXES and not any(
            part.lower() in INPUT_DIRECTORIES for part in file.parts[:-1]
        ):
            continue
        inputs.append(path)
    return path_inputs(inputs).subway_mosaic_only


def subway_only_since_release(app, event, repository, sha):
    """Skip an automatic Where build only when the published app is current."""
    from Tools.InstallerKit.installer_update_feed import (
        GitHubUpdateFeed,
        app_in,
        channel_in,
    )

    if app.id != "where" or event.get("forced") is not False or event["after"] != sha:
        return False
    try:
        root = repository_root(__file__)
        ensure_push_history(root, sha)
        before = event["before"]
        if not subway_only_changes(root, before, sha):
            return False

        # A web push can supersede an earlier app build before it publishes.
        # Check everything since the last installable release as well.
        feed = GitHubUpdateFeed(repository, os.environ["GH_TOKEN"])
        catalog, _ = feed.load()
        published = app_in(catalog, app.id)
        channel = channel_in(catalog, app.id, "main")
        if (
            not channel
            or published["bundleIdentifier"] != app.bundle_identifier
            or channel["active"] is not True
            or "buildStatus" in channel
        ):
            return False
        validate_channel(app.id, channel, repository, os.environ["INSTALLER_FEED_URL"])
        base = channel["releases"][0]["sha"]
        return base == before or subway_only_changes(root, base, sha)
    except (
        OSError,
        ValueError,
        KeyError,
        TypeError,
        AttributeError,
        HTTPException,
        subprocess.SubprocessError,
    ) as error:
        print(
            f"Cannot verify changes since the last release ({type(error).__name__}). Keeping the archive.",
            file=sys.stderr,
        )
        return False


def plan_distribution(args, event, plan, retry):
    from Tools.InstallerKit.installer_update_feed import (
        GitHubUpdateFeed,
        retirement_channels,
    )

    selected = []
    if not is_current(plan, args.repository, github_fetch):
        plan = None
    if isinstance(plan, Retirement) and not args.app:
        feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
        if not any(
            retirement_channels(feed.load_for_deployment(), plan.channel, retry=retry)
        ):
            plan = None
    if isinstance(plan, Publication):
        apps = (
            [args.app]
            if args.app
            else enabled_apps(json.loads(os.environ["INSTALLER_VARIABLES"]))
        )
        for app_id in apps:
            app = load_app(app_id)
            if not source_available(app, plan, args.repository, github_fetch):
                print(
                    f"Skipping {app.id}: source directory is absent at the selected commit.",
                    file=sys.stderr,
                )
            elif args.event_name == "push" and subway_only_since_release(
                app, event, args.repository, args.sha
            ):
                print(
                    f"Skipping {app.id}: only Subway Mosaic and documentation changed since the last main build.",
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
            retry = int(os.environ.get("GITHUB_RUN_ATTEMPT", "1")) > 1
            if args.command == "retire":
                from Tools.InstallerKit.installer_update_feed import GitHubUpdateFeed

                feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
                if not isinstance(plan, Retirement):
                    raise ValueError("Retirement requires an ineligible PR")
                feed.retire(plan.pull_request, github_fetch, retry=retry)
                return 0
            output = plan_distribution(args, event, plan, retry)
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
