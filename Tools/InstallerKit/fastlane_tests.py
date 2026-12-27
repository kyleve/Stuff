"""Run Fastlane's tests with pinned Ruby and Minitest outside Bundler."""

import argparse
from pathlib import Path
import subprocess
import sys

from Tools.repository import checkout_files, repository_root


FASTLANE = Path("Tools/InstallerKit/Fastlane")
# A deleted suite is invisible to discovery. Passing lanes alone cannot
# establish that the packaged gem or its checkout boundary still works.
REQUIRED = {
    "signing_workflow_test.rb",
    "package_test.rb",
    "imports_test.rb",
    "checkout_test.rb",
}


def discover(root):
    directory = FASTLANE / "test"
    files = []
    for path in checkout_files(root, directory):
        if not path.endswith("_test.rb"):
            continue
        source = root / path
        if not source.is_file() or source.resolve() != source:
            raise ValueError(f"Missing or linked Fastlane test: {path}")
        files.append(path)
    missing = {str(directory / name) for name in REQUIRED} - set(files)
    if missing:
        raise ValueError(
            f"Missing required Fastlane tests: {', '.join(sorted(missing))}"
        )
    return files


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--list", action="store_true", help="Print one JSON record per test"
    )
    args = parser.parse_args()
    root = repository_root(__file__)
    return subprocess.run(
        [
            "mise",
            "exec",
            "--",
            "ruby",
            "-I",
            FASTLANE / "lib",
            FASTLANE / "run_tests.rb",
            "list" if args.list else "run",
            *discover(root),
        ],
        cwd=root,
    ).returncode


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(f"error: {error}")
