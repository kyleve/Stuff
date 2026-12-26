"""Prepare local catalogs for the website and optionally for installation."""

import argparse
import json
from pathlib import Path
import sys

from .catalog import validate_and_encode_feed
from .installation import installation_files
from .registration import registered_sites
from .website import website


def write_files(root, files):
    root.mkdir(parents=True)
    for relative, content in files:
        target = root / relative
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_bytes(content)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--catalogs", type=Path, required=True)
    parser.add_argument("--registrations", type=Path)
    parser.add_argument("--repository", required=True)
    parser.add_argument("--feed-url", required=True)
    parser.add_argument("--artwork-root", type=Path, required=True)
    parser.add_argument("--web", type=Path, required=True)
    parser.add_argument("--install", type=Path)
    args = parser.parse_args()
    try:
        registrations = {}
        if args.registrations:
            registrations = registered_sites(
                json.loads(args.registrations.read_bytes())
            )
        catalogs = json.loads(args.catalogs.read_bytes())
        if not isinstance(catalogs, list) or not catalogs:
            raise ValueError("Expected a batch of catalogs")
        # A malformed last scenario must not leave earlier scenarios ready for use.
        output = []
        for catalog in catalogs:
            feed = validate_and_encode_feed(
                catalog, args.repository, args.feed_url, registrations
            )
            data, artwork = website(
                catalog,
                args.repository,
                args.feed_url,
                registrations,
                args.artwork_root.resolve(),
            )
            installation = (
                list(installation_files(catalog, feed)) if args.install else None
            )
            output.append(
                (json.dumps(data, ensure_ascii=False).encode(), artwork, installation)
            )

        args.web.mkdir()
        if args.install:
            args.install.mkdir()
        for index, (data, artwork, installation) in enumerate(output):
            web = args.web / str(index)
            write_files(web / "public", artwork.items())
            (web / "site.json").write_bytes(data)
            if installation is not None:
                write_files(args.install / str(index), installation)
    except (OSError, ValueError, KeyError, TypeError, OverflowError) as error:
        print(error, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
