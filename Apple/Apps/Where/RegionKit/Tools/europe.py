"""Prepare the reviewed European data release."""

import argparse
import json
from pathlib import Path
import tempfile

from gis.europe import TOOLS, build, fetch


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--fetch", action="store_true")
    parser.add_argument("--cache", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    if args.output.exists() or args.output.is_symlink():
        parser.error("Use a new output directory")
    output, cache = args.output.resolve(), args.cache.resolve()
    if (
        args.cache.is_symlink()
        or output == cache
        or output in cache.parents
        or cache in output.parents
        or any(
            path == TOOLS.parent or TOOLS.parent in path.parents
            for path in (cache, output)
        )
    ):
        parser.error("Use separate cache and output directories outside RegionKit")
    pin = json.loads((TOOLS / "europe.json").read_text())
    if args.fetch:
        fetch(pin, args.cache)
    with tempfile.TemporaryDirectory(dir=args.output.parent) as tmp:
        stage = Path(tmp) / "europe"
        stage.mkdir()
        build(pin, args.cache, stage)
        if args.output.exists() or args.output.is_symlink():
            parser.error("Use a new output directory")
        stage.rename(args.output)


if __name__ == "__main__":
    main()
