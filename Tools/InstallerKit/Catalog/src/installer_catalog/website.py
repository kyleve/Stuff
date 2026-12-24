"""Project the latest visible builds and referenced artwork for the Astro library."""

import hashlib
from urllib.parse import urlsplit

from .installation import install_url, site_url
from .registration import AppPresentation


def app_artwork(app, presentation, base_path, artwork_root, files):
    """Copy trusted artwork; a missing registration produces a monogram in Astro."""
    urls = {}
    for key, path in (
        ("icon", presentation.icon),
        ("darkIcon", presentation.dark_icon),
    ):
        urls[key] = None
        if path is None:
            continue
        source = (artwork_root / path).resolve()
        if artwork_root not in source.parents:
            raise ValueError("App artwork must stay inside the repository")
        contents = source.read_bytes()
        if not contents.startswith(b"\x89PNG\r\n\x1a\n"):
            raise ValueError(f"App artwork is not a PNG: {path}")
        relative = f"assets/{app['id']}/{hashlib.sha256(contents).hexdigest()[:16]}.png"
        files[relative] = contents
        urls[key] = base_path + relative
    return {"subtitle": presentation.subtitle, **urls}


def channel_data(channel, repository):
    name = channel["name"]
    status = channel.get("buildStatus")
    progress = None
    if status:
        run = status["id"]
        progress = {
            "state": status["state"],
            "runURL": f"https://github.com/{repository}/actions/runs/{run['run']}/attempts/{run['attempt']}",
        }
    if not channel["active"]:
        if progress:
            return {"name": name, **progress}
        return {
            "name": name,
            "state": "retired" if channel["releases"] else "unpublished",
        }

    release = channel["releases"][0]
    identity = release["id"]
    details = release.get("buildDetails")
    # The browser must display the same run and size as the native client.
    if (
        max(
            identity["run"], identity["attempt"], details["sizeBytes"] if details else 0
        )
        >= 2**53
    ):
        raise ValueError("Displayed build exceeds JavaScript's safe integer limit")
    return {
        "name": name,
        "state": "active",
        "release": {
            "id": {"run": identity["run"], "attempt": identity["attempt"]},
            "sha": release["sha"],
            "publishedAt": release["publishedAt"],
            "bundleVersion": release["bundleVersion"],
            "baseSHA": release.get("baseSHA"),
            "historyChanged": release["historyChanged"],
            "commits": [
                {"sha": entry["sha"], "subject": entry["subject"]}
                for entry in release["commits"]
            ],
            **(
                {
                    "buildDetails": {
                        key: details[key]
                        for key in ("version", "minimumOSVersion", "sizeBytes")
                    }
                }
                if details
                else {}
            ),
        },
        "installURL": install_url(release["manifestURL"]),
        **({"buildStatus": progress} if progress else {}),
    }


def website(catalog, repository, feed_url, registrations, artwork_root):
    root = site_url(feed_url)
    base_path = urlsplit(root).path
    artwork = {}
    apps = []
    for app in sorted(
        catalog["apps"], key=lambda value: (value["name"].casefold(), value["id"])
    ):
        entry = registrations.get(app["id"])
        branding = (
            entry.presentation
            if entry
            else AppPresentation("Development build", None, None)
        )
        apps.append(
            {
                "id": app["id"],
                "name": app["name"],
                "bundleIdentifier": app["bundleIdentifier"],
                "presentation": app_artwork(
                    app, branding, base_path, artwork_root, artwork
                ),
                "channels": [
                    channel_data(channel, repository) for channel in app["channels"]
                ],
            }
        )
    return {
        "siteURL": root,
        "basePath": base_path,
        "repository": repository,
        "apps": apps,
    }, artwork
