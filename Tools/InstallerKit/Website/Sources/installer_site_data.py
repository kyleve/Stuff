"""Validate installer publication data and prepare Astro's input and public files."""

from dataclasses import dataclass
import hashlib
import json
import re
from urllib.parse import urlsplit

from Tools.repository import repository_root
from Tools.InstallerKit.Registry.Sources.installer_apps import (
    AppPresentation,
    load_site_apps,
)
from Tools.InstallerKit.Catalog.Sources.installer_installation import (
    install_url,
    manifest,
    manifest_path,
    site_url,
    validate_channel,
)
from Tools.InstallerKit.Catalog.Sources.installer_catalog import read_catalog


SOURCE_ROOT = repository_root(__file__)


@dataclass(frozen=True)
class PreparedSite:
    """Validated presentation data and the exact files deployed with its pages."""

    data: dict
    files: dict


def app_artwork(app, presentation, base_path, files):
    """Copy trusted artwork; a missing registration produces a monogram in Astro."""
    urls = {}
    for key, path in (
        ("icon", presentation.icon),
        ("darkIcon", presentation.dark_icon),
    ):
        urls[key] = None
        if path is None:
            continue
        source = (SOURCE_ROOT / path).resolve()
        if SOURCE_ROOT not in source.parents:
            raise ValueError("App artwork must stay inside the repository")
        contents = source.read_bytes()
        if not contents.startswith(b"\x89PNG\r\n\x1a\n"):
            raise ValueError(f"App artwork is not a PNG: {path}")
        relative = f"assets/{app['id']}/{hashlib.sha256(contents).hexdigest()[:16]}.png"
        files[relative] = contents
        urls[key] = base_path + relative
    return {"subtitle": presentation.subtitle, **urls}


def prepare_site(catalog, repository, feed_url, registered_apps=None):
    """Keep catalog, URL, identity, and retirement policy outside the HTML renderer."""
    root = site_url(feed_url)
    base_path = urlsplit(root).path
    read_catalog(catalog)
    if not re.fullmatch(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+", repository):
        raise ValueError("Invalid GitHub repository")
    registered_apps = load_site_apps() if registered_apps is None else registered_apps
    files = {
        "updates.json": json.dumps(
            catalog, ensure_ascii=False, separators=(",", ":")
        ).encode(),
        ".nojekyll": b"",
    }
    apps = []
    for app in sorted(
        catalog["apps"], key=lambda value: (value["name"].casefold(), value["id"])
    ):
        registered = registered_apps.get(app["id"])
        if registered and registered.bundle_identifier != app["bundleIdentifier"]:
            raise ValueError(
                "Catalog bundle identifier differs from its registered app"
            )
        presentation = (
            registered.presentation
            if registered
            else AppPresentation("Development build", None, None)
        )
        artwork = app_artwork(app, presentation, base_path, files)
        channels = []
        for channel in app["channels"]:
            validate_channel(app["id"], channel, repository, feed_url)
            status = channel.get("buildStatus")
            progress = (
                {
                    "state": status["state"],
                    "runURL": f"https://github.com/{repository}/actions/runs/{status['id']['run']}/attempts/{status['id']['attempt']}",
                }
                if status
                else None
            )
            if channel["active"]:
                for build in channel["releases"]:
                    path = manifest_path(app["id"], channel["name"], build["id"])
                    files[path] = manifest(app, build)
                release = channel["releases"][0]
                for commit in release["commits"]:
                    if not re.fullmatch(
                        r"[0-9a-f]{40}", commit["sha"]
                    ) or not isinstance(commit["subject"], str):
                        raise ValueError("Invalid commit in release notes")
                channels.append(
                    {
                        "name": channel["name"],
                        "state": "active",
                        "release": release,
                        "installURL": install_url(release["manifestURL"]),
                        **({"buildStatus": progress} if progress else {}),
                    }
                )
            elif progress:
                channels.append({"name": channel["name"], **progress})
            else:
                channels.append(
                    {
                        "name": channel["name"],
                        "state": "retired" if channel["releases"] else "unpublished",
                    }
                )
        apps.append(
            {
                "id": app["id"],
                "name": app["name"],
                "bundleIdentifier": app["bundleIdentifier"],
                "presentation": artwork,
                "channels": channels,
            }
        )
    return PreparedSite(
        {
            "siteURL": root,
            "basePath": base_path,
            "repository": repository,
            "apps": apps,
        },
        files,
    )
