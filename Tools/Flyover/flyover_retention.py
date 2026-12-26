"""Retain a week of captures plus each app's newest and live release. Keep every tag."""

import argparse
from datetime import datetime, timedelta, timezone
import os
import sys

from Tools.Flyover.flyover_apps import load_apps
from Tools.Flyover.flyover_releases import (
    GitHub,
    Release,
    latest_by_app,
)
from Tools.Flyover.flyover_selection import checked_selection, decode_selection


def expired_releases(
    releases: list[Release],
    tags: dict[str, str],
    deployed: dict,
    app_ids: set[str],
    now: datetime,
) -> list[int]:
    present = checked_selection(deployed, app_ids)
    if not present:
        raise ValueError("An empty deployment cannot authorize retention")
    published = {r.capture.tag: r for r in releases if r.published is not None}
    if not set(present.values()) <= published.keys():
        raise ValueError("Missing deployed Flyover release")
    protected = set(present.values())
    protected.update(
        release.capture.tag for release in latest_by_app(releases).values()
    )
    cutoff = now - timedelta(days=7)
    expired = []
    for tag, release in published.items():
        if tags.get(tag) != release.capture.commit:
            raise ValueError("Missing or conflicting Flyover tag")
        release.uploaded()
        if tag not in protected and release.published < cutoff:
            expired.append(release.identifier)
    return expired


def prune(github: GitHub, deployed: dict, now: datetime) -> None:
    # Validate the complete deployment and release inventory before the first DELETE.
    expired = expired_releases(
        github.releases(),
        github.tags(),
        deployed,
        {app.app_id for app in load_apps()},
        now,
    )
    for identifier in expired:
        github.api(f"releases/{identifier}", "--method", "DELETE")


def main(arguments=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument("--deployed", required=True)
    args = parser.parse_args(arguments)
    try:
        prune(
            GitHub(os.environ["GITHUB_REPOSITORY"]),
            decode_selection(args.deployed),
            datetime.now(timezone.utc),
        )
    except Exception as error:
        print(f"Flyover retention stopped ({type(error).__name__})", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
