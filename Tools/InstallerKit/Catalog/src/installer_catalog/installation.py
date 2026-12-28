"""Canonical HTTPS locations and OTA manifests for registered iOS app releases."""

from datetime import datetime
import plistlib
import re
from urllib.parse import urlsplit, urlencode

from .registration import validate_app_id, validate_metadata


def release_tag(app_id, channel, identifier):
    validate_app_id(app_id)
    if not re.fullmatch(r"main|pr-[1-9][0-9]*", channel):
        raise ValueError("Invalid distribution channel")
    for key in ("run", "attempt"):
        if type(identifier[key]) is not int or identifier[key] < 1:
            raise ValueError("A positive GitHub run ID and attempt are required")
    return f"installer-{app_id}-{channel}-{identifier['run']}-{identifier['attempt']}"


def validate_repository(repository):
    if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository):
        raise ValueError("Invalid GitHub repository")


def asset_url(repository, app_id, channel, identifier):
    validate_repository(repository)
    return f"https://github.com/{repository}/releases/download/{release_tag(app_id, channel, identifier)}/app.ipa"


def site_url(feed_url):
    value = urlsplit(feed_url)
    if (
        not feed_url.startswith("https://")
        or value.scheme != "https"
        or not value.hostname
        or any(char.isspace() for char in feed_url)
        or "//" in value.path
        or value.username is not None
        or value.password is not None
        or value.port is not None
        or value.query
        or value.fragment
        or not feed_url.endswith("/updates.json")
        or not re.fullmatch(r"/[A-Za-z0-9_./~-]+", value.path)
        or any(part in (".", "..") for part in value.path.split("/"))
    ):
        raise ValueError(
            "Feed URL must be an HTTPS updates.json URL without credentials, port, query, or fragment"
        )
    return feed_url[: -len("updates.json")]


def manifest_path(app_id, channel, identifier):
    release_tag(
        app_id, channel, identifier
    )  # Validate channel and build identity first.
    return f"manifests/{app_id}/{channel}/{identifier['run']}-{identifier['attempt']}.plist"


def manifest_url(feed_url, app_id, channel, identifier):
    return site_url(feed_url) + manifest_path(app_id, channel, identifier)


def install_url(manifest):
    return "itms-services://?" + urlencode(
        {"action": "download-manifest", "url": manifest}
    )


def validate_bundle_version(value):
    if not isinstance(value, str) or not re.fullmatch(
        r"[0-9]+(?:\.[0-9]+){0,2}", value
    ):
        raise ValueError("IPA CFBundleVersion must be a numeric bundle version")
    return value


def validate_build_details(value):
    """Optional catalog details, read from the signed IPA when publishing new builds."""
    if not isinstance(value, dict):
        raise ValueError("Build details must be an object")
    for key in ("version", "minimumOSVersion"):
        if not isinstance(value.get(key), str) or not re.fullmatch(
            r"[0-9]+(?:\.[0-9]+){0,2}", value[key]
        ):
            raise ValueError(f"Build details {key} must be a numeric version")
    if type(value.get("sizeBytes")) is not int or value["sizeBytes"] <= 0:
        raise ValueError("Build details sizeBytes must be a positive integer")
    return value


def validate_pull_request_title(value):
    if not isinstance(value, str) or not value.strip():
        raise ValueError("Pull request title must be nonempty text")
    return value


def validate_release(release, repository, app_id, channel, feed_url):
    expected_manifest = manifest_url(feed_url, app_id, channel, release["id"])
    if release["manifestURL"] != expected_manifest:
        raise ValueError(
            "Manifest URL does not match this app, channel, build, and Pages site"
        )
    if release["ipaURL"] != asset_url(repository, app_id, channel, release["id"]):
        raise ValueError("IPA URL does not match this GitHub release")
    validate_bundle_version(release["bundleVersion"])
    if "buildDetails" in release:
        validate_build_details(release["buildDetails"])
    if release.get("pullRequestTitle") is not None:
        if channel == "main":
            raise ValueError("Main releases cannot have a pull request title")
        validate_pull_request_title(release["pullRequestTitle"])


def validate_history(release):
    # The controller only has a receipt when it checks the release URLs.
    # Installed apps decode history on every retained release, even a retired one.
    base = release.get("baseSHA")
    if base is not None and not re.fullmatch(r"[0-9a-f]{40}", base):
        raise ValueError("Invalid base commit")
    if type(release["historyChanged"]) is not bool or not isinstance(
        release["commits"], list
    ):
        raise ValueError("Invalid release history")
    seen = set()
    for commit in release["commits"]:
        sha = commit["sha"]
        if not re.fullmatch(r"[0-9a-f]{40}", sha) or not isinstance(
            commit["subject"], str
        ):
            raise ValueError("Invalid commit in release notes")
        if sha in seen:
            raise ValueError("Duplicate commit in release notes")
        seen.add(sha)


def validate_native_build_id(identifier):
    """Check the range after the command or reader has validated the positive integers."""
    if max(identifier["run"], identifier["attempt"]) >= 2**64:
        raise ValueError(
            "The distribution build identity exceeds the installed client's UInt64 limit"
        )
    return identifier


def build_order(identifier):
    # A newer run can replace legacy progress whose attempt exceeds UInt64.
    # Check the range on new records and on the feed we actually serve.
    return identifier["run"], identifier["attempt"]


def validate_displayed_build(identifier, details):
    """A new release must display the same run and size on the web and in the app."""
    size = details["sizeBytes"] if details else 0
    if max(identifier["run"], identifier["attempt"], size) >= 2**53:
        raise ValueError("Displayed build exceeds JavaScript's safe integer limit")


def validate_channel(app_id, channel, repository, feed_url):
    name = channel["name"]
    if (
        not re.fullmatch(r"main|pr-[1-9][0-9]*", name)
        or type(channel["active"]) is not bool
        or not isinstance(channel["releases"], list)
    ):
        raise ValueError("Invalid update channel")
    if channel["active"] and not channel["releases"]:
        raise ValueError("Active channel has no releases")
    prior = None
    if "buildStatus" in channel:
        # Progress belongs to the next attempt, never an already published build.
        validate_native_build_id(channel["buildStatus"]["id"])
        prior = build_order(channel["buildStatus"]["id"])
    for release in channel["releases"]:
        validate_release(release, repository, app_id, name, feed_url)
        validate_history(release)
        validate_native_build_id(release["id"])
        order = build_order(release["id"])
        if "buildDetails" in release and release["buildDetails"]["sizeBytes"] >= 2**63:
            raise ValueError("Build size exceeds the installed client's Int64 limit")
        if prior is not None and order >= prior:
            raise ValueError("Releases must be unique and newest first")
        prior = order
        if not re.fullmatch(r"[0-9a-f]{40}", release["sha"]):
            raise ValueError("Invalid build commit")
        if not re.fullmatch(
            r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z", release["publishedAt"], re.ASCII
        ):
            raise ValueError("Publication date must use UTC")
        datetime.fromisoformat(release["publishedAt"].replace("Z", "+00:00"))


def manifest(app, release):
    validate_metadata(app)
    return plistlib.dumps(
        {
            "items": [
                {
                    "assets": [{"kind": "software-package", "url": release["ipaURL"]}],
                    "metadata": {
                        "bundle-identifier": app["bundleIdentifier"],
                        "bundle-version": release["bundleVersion"],
                        "kind": "software",
                        "title": app["name"],
                    },
                }
            ]
        },
        fmt=plistlib.FMT_XML,
    )


def installation_files(catalog, feed):
    """Installed builds may request an older release the website never displays."""
    yield "updates.json", feed
    for app in catalog["apps"]:
        for channel in app["channels"]:
            if channel["active"]:
                for release in channel["releases"]:
                    path = manifest_path(app["id"], channel["name"], release["id"])
                    yield path, manifest(app, release)
