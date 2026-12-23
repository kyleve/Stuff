"""Export one group's stage-0 inputs for a full isolation rehearsal."""

import argparse
from pathlib import Path
import subprocess

from Tools.CI.Sources.ci_test_boundaries import private_owner
from Tools.repository import repository_root


def export_group(root, group, destination):
    """Start clean so stale modules from another group cannot satisfy a read."""
    paths = subprocess.check_output(
        ["git", "ls-files", "-z"], cwd=root, text=True
    ).split("\0")[:-1]
    owners = {path: private_owner(path) for path in paths}
    # A family export includes its members. A module export deliberately
    # omits even sibling tests so an accidental private import fails.
    included = {
        owner
        for owner in owners.values()
        if owner
        and (
            owner == group
            or owner.partition("/")[0] == group
            and not owner.startswith("Apple/")
        )
    }
    if not included:
        raise ValueError(f"Unknown private test group: {group}")
    destination.mkdir()
    allowed = "".join(
        path + "\0"
        for path, owner in owners.items()
        if owner is None or owner in included
    )
    subprocess.run(
        [
            "git",
            "checkout-index",
            f"--prefix={destination.resolve()}/",
            "-z",
            "--stdin",
        ],
        cwd=root,
        input=allowed,
        text=True,
        check=True,
    )
    # Test discovery inspects the index. Using the original .git here
    # would also expose the omitted files to tests that inspect history.
    subprocess.run(["git", "init", "-q", "-b", "isolated"], cwd=destination, check=True)
    subprocess.run(["git", "add", "--force", "."], cwd=destination, check=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("group")
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    export_group(repository_root(__file__), args.group, args.destination)
