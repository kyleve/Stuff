"""Run the private signing gem tests outside the Fastlane bundle."""

import argparse
import sys

from Tools.repository import checkout_files, repository_root
from Tools.Testing.tool_tests import run


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--list", action="store_true", help="Print one JSON record per test"
    )
    args = parser.parse_args()
    root = repository_root(__file__)
    directory = "Tools/InstallerKit/Fastlane/test"
    # A passing lane suite cannot compensate for a skipped package check.
    files = {}
    for path in checkout_files(root, directory):
        if not path.endswith("_test.rb"):
            continue
        source = root / path
        if not source.is_file() or source.resolve() != source:
            raise ValueError(f"Missing or linked Fastlane test: {path}")
        files[path] = path
    if not files:
        raise ValueError("No Fastlane tests found")
    return run(root, files, list_only=args.list)


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError) as error:
        sys.exit(f"error: {error}")
