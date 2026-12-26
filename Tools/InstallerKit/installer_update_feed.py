"""Report progress or publish a verified app receipt to the shared installer catalog."""

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys

from Tools.InstallerKit.Catalog.src.installer_catalog.catalog import BuildStatus
from Tools.InstallerKit.catalog_manager import ClearPreparing
from Tools.InstallerKit.catalog_writer import (
    clear_superseded,
    publish_receipt,
    publish_status,
)
from Tools.InstallerKit.github_api import github_fetch
from Tools.InstallerKit.github_catalog import GitHubUpdateFeed
from Tools.InstallerKit.installer_installation import build_id


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--receipt", type=Path)
    mode.add_argument("--clear-superseded", action="store_true")
    mode.add_argument("--status", choices=("preparing", "failed"))
    parser.add_argument("--app")
    parser.add_argument("--channel")
    parser.add_argument("--sha")
    parser.add_argument("--run")
    parser.add_argument("--attempt")
    parser.add_argument("--repository", required=True)
    parser.add_argument("--feed-url", required=True)
    args = parser.parse_args(argv)
    if (args.status or args.clear_superseded) and not all(
        (args.app, args.channel, args.sha, args.run, args.attempt)
    ):
        parser.error(
            "Status updates require --app, --channel, --sha, --run, and --attempt"
        )
    if args.clear_superseded and args.channel != "main":
        parser.error("--clear-superseded is only valid for main archives")
    try:
        if args.receipt and not args.receipt.exists():
            print("No publication receipt; update catalog unchanged.")
            return 0
        feed = GitHubUpdateFeed(args.repository, os.environ.get("GH_TOKEN", ""))
        if args.clear_superseded:
            clearing = ClearPreparing(build_id(args.run, args.attempt), args.sha)
            clear_superseded(args.app, clearing, feed, github_fetch)
        elif args.status:
            publish_status(
                args.app,
                args.channel,
                BuildStatus(args.status, build_id(args.run, args.attempt), args.sha),
                feed,
                github_fetch,
            )
        else:
            publish_receipt(
                json.loads(args.receipt.read_text()), feed, github_fetch, args.feed_url
            )
    except (
        OSError,
        ValueError,
        KeyError,
        TypeError,
        subprocess.CalledProcessError,
    ) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
