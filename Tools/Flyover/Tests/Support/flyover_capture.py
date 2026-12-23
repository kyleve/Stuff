"""Simulate the hosted app for both custom-runner and Xcode command tests."""

import os
from pathlib import Path

from Tools.Flyover.Tests.Support.flyover_test_support import (
    flyover_manifest_fixture,
    png_fixture,
    write_manifest,
)


def capture(environment):
    root = Path(environment["FLYOVER_EXPORT_DIRECTORY"])
    manifest = flyover_manifest_fixture()
    manifest["build"] = {
        "commit": environment["FLYOVER_EXPORT_COMMIT"],
        "dirty": environment["FLYOVER_EXPORT_DIRTY"] == "true",
        "branch": environment.get("FLYOVER_EXPORT_BRANCH") or None,
        "generatedAt": environment["FLYOVER_EXPORT_GENERATED_AT"],
        "xcodeVersion": environment["FLYOVER_EXPORT_XCODE_VERSION"],
        "simulatorDevice": environment["FLYOVER_EXPORT_SIMULATOR_DEVICE"],
        "simulatorOS": environment["FLYOVER_EXPORT_SIMULATOR_OS"],
    }
    profile = manifest["profiles"].pop()
    image = manifest["images"].pop()
    paths = {}
    for name in environment["FLYOVER_EXPORT_PROFILES"].split(","):
        relative = f"images/screen-0001/variant-0001/{name}.png"
        path = root / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(png_fixture())
        paths[name] = relative
        manifest["profiles"].append(
            {
                **profile,
                "id": name,
                "title": name,
                "colorScheme": "dark" if name == "phone-dark" else "light",
            }
        )
        manifest["images"].append(
            {**image, "profileID": name, "relativePath": relative}
        )
    manifest["screens"][0]["variants"][0]["imagesByProfile"] = paths
    if environment.get("FLYOVER_INVALID_MANIFEST") == "missing-application":
        del manifest["application"]
    write_manifest(root, manifest)


if __name__ == "__main__":
    capture(os.environ)
