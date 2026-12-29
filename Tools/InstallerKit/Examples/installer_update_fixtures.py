"""Public catalog fixtures shared by site validation and local visual previews."""

import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

from Tools.InstallerKit.Examples.releases import FEED_URL, REPO, catalog, identity
from Tools.InstallerKit.installer_site_data import SiteBranding, prepared_sites
from Tools.repository import INSTALLER_WORKSPACE, repository_root
from Tools.Web.astro_site import build_environment


LANTERN = identity("lantern", "Lantern Dev", "com.example.lantern")
EXAMPLE = identity("example", "Example Dev", "com.example.development")


def example_branding():
    site = {
        "subtitle": "A field guide for nights outside.",
        "icon": "Lantern.png",
        "darkIcon": "Lantern-Dark.png",
    }
    return SiteBranding(
        registrations=[{**LANTERN, "site": site}, EXAMPLE],
        artwork_root=Path(__file__).resolve().with_name("Artwork"),
    )


def site_scenarios():
    """The same deterministic catalogs drive local previews and WebKit snapshots."""
    from copy import deepcopy

    # Long release notes exercise wrapping and scrolling.
    full = catalog(
        LANTERN,
        latest_subjects=(
            "Keep the last map available after leaving the trailhead",
            "Restore the saved route when returning from Settings",
            "Show every incoming commit, including changes from skipped builds",
            "Make campsite names easier to read on narrow screens",
            "Keep the compass visible when the device is offline",
            "Display the next sunrise in the time zone of the campsite",
            "Save the last campfire location when closing the map",
            "Retain complete release notes when several builds arrive between checks",
        ),
    )
    full["apps"] += catalog(EXAMPLE)["apps"]

    # Copy each state so one preview cannot change another fixture.
    unavailable = deepcopy(full)
    unavailable["apps"][0]["channels"][1]["releases"][0]["historyChanged"] = True
    retired = deepcopy(unavailable)
    retired["apps"][0]["channels"][1]["active"] = False
    legacy = catalog({**EXAMPLE, "name": "Example Development With a Longer Name"})
    legacy["apps"][0]["channels"] = legacy["apps"][0]["channels"][1:]
    for release in legacy["apps"][0]["channels"][0]["releases"]:
        del release["buildDetails"]
    preparing = deepcopy(full)
    preparing["apps"][0]["channels"][1].update(
        {
            "active": False,
            "releases": [],
            "buildStatus": {
                "state": "preparing",
                "id": {"run": 3, "attempt": 1},
                "sha": "3" * 40,
            },
        }
    )
    failed = deepcopy(preparing)
    failed["apps"][0]["channels"][1]["buildStatus"]["state"] = "failed"
    rebuilding = deepcopy(full)
    rebuilding["apps"][0]["channels"][1]["buildStatus"] = deepcopy(
        preparing["apps"][0]["channels"][1]["buildStatus"]
    )
    unpublished = deepcopy(preparing)
    del unpublished["apps"][0]["channels"][1]["buildStatus"]
    return {
        "full": full,
        "unavailable-history": unavailable,
        "retired": retired,
        "empty": {"schemaVersion": 3, "apps": []},
        "missing-details": legacy,
        "preparing": preparing,
        "failed": failed,
        "rebuilding": rebuilding,
        "unpublished": unpublished,
    }


def unit_data():
    with prepared_sites(
        list(site_scenarios().values()), REPO, FEED_URL, branding=None
    ) as sites:
        data = [json.loads((site.web / "site.json").read_bytes()) for site in sites]
    return json.dumps(data, ensure_ascii=False).encode()


def write_fixture(output, content):
    """Only replace a prior fixture once the complete new file is ready."""
    output.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=output.parent) as temporary:
        staged = Path(temporary) / output.name
        staged.write_bytes(content)
        os.replace(staged, output)


def main():
    parser = argparse.ArgumentParser(
        description="Prepare the installer site's Node test input."
    )
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument(
        "--output", type=Path, help="Save the prepared array for direct Node runs"
    )
    mode.add_argument(
        "--test",
        action="store_true",
        help="Prepare fresh data and run the website tests",
    )
    args = parser.parse_args()
    try:
        data = unit_data()
        if args.output:
            write_fixture(args.output, data)
            return 0
        with tempfile.TemporaryDirectory(prefix="installer-unit-") as temporary:
            path = Path(temporary).resolve() / "unit.json"
            path.write_bytes(data)
            status = subprocess.run(
                ["node", "--test", "tests/*.test.ts"],
                cwd=repository_root(__file__) / INSTALLER_WORKSPACE,
                env=dict(build_environment(), INSTALLER_UNIT_DATA=str(path)),
            ).returncode
            return status if status >= 0 else 128 - status
    except (
        OSError,
        ValueError,
        KeyError,
        TypeError,
        subprocess.CalledProcessError,
    ) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
