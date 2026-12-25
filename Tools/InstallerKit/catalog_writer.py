"""Recheck each catalog change against live state and request Pages after saving."""

from datetime import datetime, timezone
import re
import subprocess
from typing import Callable, Optional

from Tools.InstallerKit.catalog_manager import (
    ClearPreparing,
    apply_change,
    latest_release,
    retire_pr,
)
from Tools.InstallerKit.distribution_checks import approved_state, observe
from Tools.InstallerKit.distribution_policy import (
    Publication,
    Retirement,
    matches_source,
)
from Tools.InstallerKit.git_history import changes_since
from Tools.InstallerKit.installer_apps import load_app
from Tools.InstallerKit.installer_installation import (
    build_id,
    validate_pull_request_title,
    validate_release,
)


def _write(feed, message: str, edit: Callable[[dict], Optional[dict]]) -> None:
    for _ in range(5):
        catalog, revision = feed.load()
        updated = edit(catalog)
        if updated is None:
            return
        if updated != catalog and not feed.replace(
            updated, revision=revision, message=message
        ):
            # The predecessor, PR title and permission can all change before a retry.
            continue
        # A previous attempt may have saved this exact result and lost the dispatch.
        feed.deploy()
        return
    raise ValueError("Update catalog changed repeatedly; rerun this workflow")


def _write_channel(feed, app, channel, edit):
    feed.ensure_branch()
    _write(feed, f"Update {app.id} channel {channel}", edit)


def retire_pull_request(plan: Retirement, feed, fetch, *, retry=False):
    """Retire all apps in the catalog, even ones no longer registered."""
    if not isinstance(plan, Retirement):
        raise ValueError("Retirement requires an ineligible PR")

    def edit(catalog):
        if approved_state(plan, feed.repository, fetch) is None:
            return None
        return retire_pr(catalog, plan, retry=retry)

    _write(feed, f"Retire {plan.channel}", edit)


def _pr_number(channel):
    if channel == "main":
        return None
    if not re.fullmatch(r"pr-[1-9][0-9]*", channel):
        raise ValueError("Invalid distribution channel")
    return int(channel[3:])


def publish_receipt(receipt, feed, fetch, feed_url, run=subprocess.run):
    app = load_app(receipt["appID"])
    channel = receipt["channel"]
    number = _pr_number(channel)
    if receipt["action"] == "publish":
        plan = Publication(receipt["sha"], number)
        identifier = build_id(receipt["run"], receipt["attempt"])
        if not re.fullmatch(r"[0-9a-f]{40}", plan.sha):
            raise ValueError("Invalid published commit")
        validate_release(
            {**receipt, "id": identifier}, feed.repository, app.id, channel, feed_url
        )
    elif receipt["action"] == "retire" and number is not None:
        plan = Retirement(number)
    else:
        raise ValueError("Invalid publication receipt")

    def edit(catalog):
        approved = approved_state(plan, feed.repository, fetch)
        if approved is None:
            return None
        if isinstance(plan, Retirement):
            # In-flight per-app jobs can retire only the app named on their receipt.
            return apply_change(catalog, app.metadata, channel, plan)

        previous = latest_release(catalog, app.id, channel)
        release = {
            "id": identifier,
            "sha": plan.sha,
            "manifestURL": receipt["manifestURL"],
            "ipaURL": receipt["ipaURL"],
            "bundleVersion": receipt["bundleVersion"],
            "publishedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        }
        if number is not None:
            release["pullRequestTitle"] = validate_pull_request_title(approved["title"])
        if "buildDetails" in receipt:
            release["buildDetails"] = receipt["buildDetails"]
        release.update(
            changes_since(previous["sha"] if previous else None, plan.sha, run)
        )
        return apply_change(catalog, app.metadata, channel, release)

    _write_channel(feed, app, channel, edit)


def publish_status(app_id, channel, status, feed, fetch):
    """Progress never enables an install, so it need not wait for mergeability."""
    app = load_app(app_id)
    status.metadata()
    plan = Publication(status.sha, _pr_number(channel))

    def edit(catalog):
        current = observe(plan, feed.repository, fetch)
        if not matches_source(plan, feed.repository, current):
            return None
        return apply_change(catalog, app.metadata, channel, status)

    _write_channel(feed, app, channel, edit)


def clear_superseded(app_id, clearing: ClearPreparing, feed, fetch):
    app = load_app(app_id)
    plan = Publication(clearing.sha, None)

    def edit(catalog):
        if approved_state(plan, feed.repository, fetch) is not None:
            return None
        return apply_change(catalog, app.metadata, plan.channel, clearing)

    _write_channel(feed, app, plan.channel, edit)
