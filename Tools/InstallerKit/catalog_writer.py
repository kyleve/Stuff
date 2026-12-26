"""Recheck each catalog change against live state and request Pages after saving."""

from datetime import datetime, timezone
import re
from typing import Callable, Optional

from Tools.InstallerKit.catalog_manager import (
    ClearPreparing,
    Release,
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
    validate_displayed_build,
    validate_pull_request_title,
    validate_release,
)


def _write(feed, message: str, edit: Callable[[dict], Optional[dict]]) -> None:
    for _ in range(5):
        catalog, revision = feed.load_for_update()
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


def publish_receipt(receipt, feed, fetch, feed_url, *, history=changes_since):
    app = load_app(receipt["appID"])
    channel = receipt["channel"]
    number = _pr_number(channel)
    if receipt["action"] == "retire" and number is not None:
        retirement = Retirement(number)

        def retire(catalog):
            if approved_state(retirement, feed.repository, fetch) is None:
                return None
            # In-flight per-app jobs can retire only the app named on their receipt.
            return apply_change(catalog, app.metadata, channel, retirement)

        return _write_channel(feed, app, channel, retire)

    if receipt["action"] != "publish":
        raise ValueError("Invalid publication receipt")
    plan = Publication(receipt["sha"], number)
    if not re.fullmatch(r"[0-9a-f]{40}", plan.sha):
        raise ValueError("Invalid published commit")
    build = {**receipt, "id": build_id(receipt["run"], receipt["attempt"])}
    validate_release(build, feed.repository, app.id, channel, feed_url)
    validate_displayed_build(build["id"], build.get("buildDetails"))

    def edit(catalog):
        approved = approved_state(plan, feed.repository, fetch)
        if approved is None:
            return None
        title = (
            validate_pull_request_title(approved["title"])
            if number is not None
            else None
        )
        previous = latest_release(catalog, app.id, channel)
        release = Release(
            build=build,
            published_at=datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            history=history(previous["sha"] if previous else None, plan.sha),
            title=title,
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
