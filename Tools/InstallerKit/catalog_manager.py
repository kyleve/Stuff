"""Calculate catalog edits from verified facts, without fetching or publishing.

Return a catalog when the site should be refreshed, even if a previous attempt
already saved that catalog. None means there is no write or refresh to perform.
"""

from copy import deepcopy
from dataclasses import dataclass
from typing import Optional, Union

from Tools.InstallerKit.Catalog.src.installer_catalog.catalog import (
    BuildStatus,
    read_catalog,
)
from Tools.InstallerKit.distribution_policy import Retirement
from Tools.InstallerKit.installer_installation import (
    build_order,
    validate_native_build_id,
)


HISTORY_LIMIT = 100


@dataclass(frozen=True)
class Release:
    """A verified installation with the facts from one approved catalog attempt."""

    build: dict
    published_at: str
    history: dict
    title: Optional[str] = None

    def metadata(self):
        # Only the installation fields come from the receipt. A receipt may
        # already contain a stale title or a comparison against another build.
        record = {
            key: self.build[key]
            for key in ("id", "sha", "manifestURL", "ipaURL", "bundleVersion")
        }
        record["publishedAt"] = self.published_at
        if self.title is not None:
            record["pullRequestTitle"] = self.title
        if "buildDetails" in self.build:
            record["buildDetails"] = self.build["buildDetails"]
        for key in ("baseSHA", "historyChanged", "commits"):
            record[key] = self.history[key]
        return record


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


def app_in(catalog, app_id):
    return next((app for app in catalog["apps"] if app["id"] == app_id), None)


def channel_in(catalog, app_id, name):
    app = app_in(catalog, app_id)
    return (
        next((channel for channel in app["channels"] if channel["name"] == name), None)
        if app
        else None
    )


def latest_release(catalog, app_id, name):
    """The first retained release is the predecessor, even after failure or retirement."""
    channel = channel_in(catalog, app_id, name)
    return channel["releases"][0] if channel and channel["releases"] else None


def retirement_channels(catalog, name, *, retry=False):
    # Removed or disabled apps can still have a live PR page or pending status.
    # On a workflow retry the write may have succeeded but dispatch failed.
    for app in catalog["apps"]:
        for channel in app["channels"]:
            if channel["name"] == name and (
                channel["active"] or "buildStatus" in channel or retry
            ):
                yield channel


def _retire(channel):
    channel["active"] = False
    channel.pop("buildStatus", None)


def retire_pr(catalog, plan: Retirement, *, retry=False) -> Optional[dict]:
    result = deepcopy(read_catalog(catalog))
    channels = list(retirement_channels(result, plan.channel, retry=retry))
    for channel in channels:
        _retire(channel)
    return result if channels else None


def apply_change(
    catalog,
    app,
    channel: str,
    change: Union[Release, BuildStatus, ClearPreparing, Retirement],
) -> Optional[dict]:
    """Edit just one app. Never let a stale status or release replace a newer one."""
    result = deepcopy(read_catalog(catalog))
    current = channel_in(result, app["id"], channel)
    if isinstance(change, ClearPreparing):
        if channel != "main":
            raise ValueError("Only superseded main builds can be cleared")
        if (
            current
            and "buildStatus" in current
            and change.matches(current["buildStatus"])
        ):
            del current["buildStatus"]
            return result
        return result if change.retry_deployment(current) else None

    current_app = app_in(result, app["id"])
    if current_app is None:
        current_app = {**app, "channels": []}
        result["apps"].append(current_app)
    elif current_app["bundleIdentifier"] != app["bundleIdentifier"]:
        raise ValueError("An installer app ID cannot change its bundle identifier")
    current_app["name"] = app["name"]

    if isinstance(change, Retirement):
        if change.channel != channel:
            raise ValueError("Retirement must match the PR channel")
        if current is None:
            # A retired channel must not create a new entry. Still reject ID reuse.
            read_catalog(result)
            return None
        _retire(current)
    elif isinstance(change, (BuildStatus, Release)):
        if current is None:
            current = {"name": channel, "active": False, "releases": []}
            current_app["channels"].append(current)
        releases = current["releases"]
        status = current.get("buildStatus")
        record = change.metadata()
        validate_native_build_id(record["id"])
        order = build_order(record["id"])
        if releases and order <= build_order(releases[0]["id"]):
            return result
        if isinstance(change, BuildStatus):
            if status and (
                order < build_order(status["id"])
                or (order == build_order(status["id"]) and status["state"] == "failed")
            ):
                return result
            current["buildStatus"] = deepcopy(record)
        else:
            current["active"] = True
            current["releases"] = [deepcopy(record)] + releases[: HISTORY_LIMIT - 1]
            if status and build_order(status["id"]) <= order:
                del current["buildStatus"]
    else:
        raise ValueError("Unsupported catalog change")
    current_app["channels"].sort(key=lambda item: item["name"])
    result["apps"].sort(key=lambda item: item["id"])
    return read_catalog(result)
