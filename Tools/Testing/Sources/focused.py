"""Focused schemes are an optimization for a measured app family."""

from pathlib import Path
import sys
import xml.etree.ElementTree as ET

from Tools.repository import repository_root
from Tools.Testing.NativeGraph.Sources.native_graph import family_bundles, read_projects


# Only this family has a paired CI measurement and dedicated schemes.
FAMILY = "MrReview"


def bundles(root: Path) -> set[str]:
    names = family_bundles(FAMILY, *read_projects(root))
    if not names:
        raise ValueError(f"No declared test targets for {FAMILY}")
    return names


def verified_schemes(root: Path, expected: set[str]):
    directory = root / "StuffApps.xcworkspace/xcshareddata/xcschemes"
    for snapshots, scheme in (
        (False, f"{FAMILY}-iOS-Tests"),
        (True, f"{FAMILY}SnapshotTests"),
    ):
        tree = ET.parse(directory / f"{scheme}.xcscheme")
        names = set()
        for test in tree.findall("./TestAction/Testables/TestableReference"):
            reference = test.find("BuildableReference")
            if (
                reference is None
                or test.get("skipped") != "NO"
                or test.find("SkippedTests") is not None
                or test.find("SelectedTests") is not None
            ):
                raise ValueError(f"Partial test membership for {scheme}")
            names.add(reference.attrib["BlueprintName"])
        required = {
            name for name in expected if name.endswith("SnapshotTests") == snapshots
        }
        if not required or names != required:
            raise ValueError(f"Unexpected test membership for {scheme}")


def main(identifiers):
    requested = {value.split("/")[0] for value in identifiers}
    if not requested:
        return 1
    try:
        root = repository_root(__file__)
        expected = bundles(root)
        if not requested <= expected:
            return 1
        verified_schemes(root, expected)
        return 0
    except (OSError, ValueError, KeyError, ET.ParseError):
        # A local request can still run in the aggregate schemes. Hosted
        # focused jobs require independent bundle and snapshot evidence.
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
