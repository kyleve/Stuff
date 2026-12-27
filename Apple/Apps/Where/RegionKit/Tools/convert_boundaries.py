"""Build the source release for the Ruby installer."""

import argparse
import json
from pathlib import Path

from gis import north_america


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--refresh", action="store_true")
    mode.add_argument("--replay", type=Path)
    parser.add_argument("--us-year", type=int)
    parser.add_argument("--us-display-year", type=int)
    parser.add_argument("--ca-year", type=int)
    parser.add_argument("--cache", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    years = args.us_year, args.us_display_year, args.ca_year
    if args.replay:
        if any(year is not None for year in years):
            parser.error("Replay takes the vintages from the lock")
        north_america.replay(
            args.cache, args.output, json.loads(args.replay.read_text())
        )
    else:
        north_america.refresh(args.cache, args.output, *years)


if __name__ == "__main__":
    main()
