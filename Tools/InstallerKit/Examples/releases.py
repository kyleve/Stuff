"""Deterministic release histories for explicit app identities."""

import hashlib

from Tools.InstallerKit.installer_installation import asset_url, manifest_url


REPO = "fixture/Stuff"
FEED_URL = "https://fixture.github.io/Stuff/updates.json"


def identity(app_id, name, bundle_identifier):
    return {"id": app_id, "name": name, "bundleIdentifier": bundle_identifier}


def catalog(app, *, latest_subjects=()):
    app_id = app["id"]
    channels = []
    for channel in ("main", "pr-42"):
        releases = []
        for run in (2, 1):
            identifier = {"run": run, "attempt": 1}
            releases.append(
                {
                    "id": identifier,
                    "sha": str(run) * 40,
                    "publishedAt": "2026-10-18T00:00:00Z",
                    "manifestURL": manifest_url(FEED_URL, app_id, channel, identifier),
                    "ipaURL": asset_url(REPO, app_id, channel, identifier),
                    "bundleVersion": "1",
                    "buildDetails": {
                        "version": "0.9.2",
                        "minimumOSVersion": "27.0",
                        "sizeBytes": 48300000,
                    },
                    "baseSHA": "1" * 40 if run > 1 else None,
                    "historyChanged": False,
                    "commits": [
                        {
                            "sha": str(run) * 40,
                            "subject": "Show <script> & commit notes",
                        }
                    ],
                }
            )
        if latest_subjects:
            # Synthetic commits need stable identities without a checkout.
            releases[0]["commits"] = [
                {"sha": hashlib.sha1(subject.encode()).hexdigest(), "subject": subject}
                for subject in latest_subjects
            ]
        channels.append({"name": channel, "active": True, "releases": releases})
    return {"schemaVersion": 3, "apps": [{**app, "channels": channels}]}
