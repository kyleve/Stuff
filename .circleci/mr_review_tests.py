"""Hydrate and verify the focused iOS run against the full job's inventory."""

import argparse
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET


sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from Tools.CI.Sources.ci_paths import MR_REVIEW_ROOT
from Tools.repository import PROJECT_MANIFESTS, repository_root
from Tools.Testing.Sources.snapshot_shards import (
    DEFAULT_PLAN,
    execution_partition,
    hydrate_references,
    load_plan,
)
from Tools.Testing.Sources.test_selection import (
    Graph,
    MR_REVIEW_HOST,
    declarations,
    read_package,
    read_projects,
)


def bundles(root: Path) -> set[str]:
    return {
        name
        for project in PROJECT_MANIFESTS
        for name in declarations((root / project).read_text())
        if name.startswith("MrReview") and name.endswith("Tests")
    }


def snapshot_suites(root):
    inventory, _ = execution_partition(load_plan(DEFAULT_PLAN), root)
    suites = {suite for suite in inventory if suite.startswith("MrReview")}
    if not suites:
        raise ValueError("No Mr Review snapshot suites found")
    return suites


def validate_scope(root):
    # A new dependency can make even a later, app-only PR affect another product.
    paths = subprocess.check_output(
        ["git", "ls-files", "-z", "--", MR_REVIEW_ROOT + "/", "mr-review"], cwd=root
    )
    graph = Graph.read(read_package(root), *read_projects(root))
    selection = graph.select([os.fsdecode(path) for path in paths.split(b"\0") if path])
    validate_selection(selection, bundles(root))


def validate_selection(selection, allowed_bundles):
    extra = (set(selection["selected"]) - allowed_bundles) | (
        set(selection["host_tests"]) - {MR_REVIEW_HOST}
    )
    if selection["mode"] != "affected" or extra:
        reason = selection["fallback_reason"] or sorted(extra) or "no affected tests"
        raise ValueError(
            f"Widen the Mr Review validation scope or run full CI: {reason}"
        )


def verify(junit, expected_bundles, expected_snapshots):
    # A partial or unreadable xcresult can still produce a valid JUnit file.
    executed = {
        case.attrib["file"]
        for case in ET.parse(junit).iter("testcase")
        if case.find("skipped") is None
    }
    actual = {suite.split("/")[0] for suite in executed}
    snapshots = {
        suite for suite in executed if suite.split("/")[0].endswith("SnapshotTests")
    }
    for kind, expected, found in (
        ("test bundles", expected_bundles, actual),
        ("snapshot suites", expected_snapshots, snapshots),
    ):
        if expected != found:
            raise ValueError(
                f"Wrong {kind}. Missing {sorted(expected - found)}, "
                f"unexpected {sorted(found - expected)}"
            )
    print(f"Verified {len(actual)} test bundles and {len(snapshots)} snapshot suites.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("hydrate")
    commands.add_parser("verify").add_argument("junit", type=Path)
    args = parser.parse_args()
    root = repository_root(__file__)
    suites = snapshot_suites(root)
    if args.command == "hydrate":
        validate_scope(root)
        with tempfile.TemporaryDirectory() as directory:
            assignment = Path(directory) / "suites.txt"
            assignment.write_text("\n".join(sorted(suites)) + "\n")
            count = hydrate_references(root, assignment)
            print(f"Verified {count} Mr Review snapshot references.")
    else:
        verify(args.junit, bundles(root), suites)


if __name__ == "__main__":
    main()
