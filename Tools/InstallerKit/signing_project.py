"""Check a generated app project against this controller's signing registration."""

import argparse
from dataclasses import dataclass
import json
from pathlib import Path
import re
import stat
import subprocess
import sys

from Tools.InstallerKit.installer_apps import (
    ArchiveProduct,
    SIGNING_REGISTRY,
    load_apps,
    signing_product,
)


# An app can require its own build settings, but it cannot redefine these checks.
SIGNING_SETTINGS = {
    "DEVELOPMENT_TEAM",
    "PRODUCT_BUNDLE_IDENTIFIER",
    "PROVISIONING_PROFILE_SPECIFIER",
    "CODE_SIGN_STYLE",
}


@dataclass(frozen=True)
class Project:
    product: ArchiveProduct
    scheme: str
    configuration: str
    overrides: dict[str, str]
    required_settings: dict[str, str]


def registered_project(app, descriptor) -> Project:
    product = signing_product(app, descriptor)
    for key in ("scheme", "configuration"):
        if not isinstance(descriptor[key], str) or not descriptor[key].strip():
            raise ValueError(f"{app.id}: expected a {key}")
    overrides = {}
    for target in descriptor["targets"]:
        name, key = target["name"], target["environment_key"]
        if not isinstance(name, str) or not name.strip() or name in overrides:
            raise ValueError(f"{app.id}: expected unique target names")
        if (
            not isinstance(key, str)
            or not re.fullmatch(r"TUIST_[A-Z0-9_]+", key)
            or key == "TUIST_DEVELOPMENT_TEAM"
            or key in overrides.values()
        ):
            raise ValueError(f"{app.id}: expected unique profile override keys")
        overrides[name] = key
    if not overrides:
        raise ValueError(f"{app.id}: expected at least one signing target")

    required = descriptor["required_settings"]
    if not isinstance(required, dict) or not all(
        isinstance(key, str) and key and isinstance(value, str)
        for key, value in required.items()
    ):
        raise ValueError(f"{app.id}: expected string requirements")
    if SIGNING_SETTINGS.intersection(required):
        raise ValueError(
            f"{app.id}: required_settings cannot override signing settings"
        )
    return Project(
        product, descriptor["scheme"], descriptor["configuration"], overrides, required
    )


def source_present(source, app):
    """load_apps validates the relative path. Only an absent component means skip."""
    if app.source_directory:
        for part in app.source_directory.split("/"):
            source = source / part
            try:
                mode = source.lstat().st_mode
            except FileNotFoundError:
                return False
            if not stat.S_ISDIR(mode):
                raise ValueError(f"{app.id}: expected a real directory at {source}")
    return True


def checked_identifiers(project, rows):
    identifiers = {}
    for row in rows:
        name = row["target"]
        if name not in project.overrides or name in identifiers:
            raise ValueError(f"Unexpected or repeated signing target: {name}")
        settings = row["buildSettings"]
        if not isinstance(settings, dict):
            raise ValueError(f"{name}: expected build settings")
        for key, value in project.required_settings.items():
            if settings.get(key) != value:
                raise ValueError(f"{name}: unexpected {key}")
        bundle = settings.get("PRODUCT_BUNDLE_IDENTIFIER")
        if not isinstance(bundle, str) or not re.fullmatch(
            r"[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)+", bundle
        ):
            raise ValueError(f"{name}: expected an explicit bundle identifier")
        identifiers[name] = bundle
    if missing := project.overrides.keys() - identifiers.keys():
        raise ValueError(f"Missing signing targets: {', '.join(sorted(missing))}")
    if len(set(identifiers.values())) != len(identifiers):
        raise ValueError("Targets must have distinct bundle identifiers")
    return identifiers


def xcode(source, *arguments):
    output = subprocess.check_output(
        ["mise", "exec", "--", "xcodebuild", "-json", *arguments], cwd=source
    )
    return json.loads(output)


def inspect_project(source, project):
    workspace = source / "StuffApps.xcworkspace"
    app_project = source / "Apps/Stuff.xcodeproj"
    if not app_project.is_dir() or not workspace.is_dir():
        raise ValueError("Expected Apps/Stuff.xcodeproj and StuffApps.xcworkspace")
    rows = xcode(
        source,
        "-showBuildSettings",
        "-project",
        app_project,
        *(arg for name in project.overrides for arg in ("-target", name)),
        "-configuration",
        project.configuration,
        "-sdk",
        "iphoneos",
    )
    identifiers = checked_identifiers(project, rows)
    listing = xcode(source, "-list", "-workspace", workspace)
    schemes = listing["workspace"]["schemes"]
    if not isinstance(schemes, list) or project.scheme not in schemes:
        raise ValueError(f"Missing scheme {project.scheme} in {workspace.name}")
    return identifiers


def check(source):
    descriptors = json.loads(SIGNING_REGISTRY.read_text())
    return {
        app.id: inspect_project(source, registered_project(app, descriptors[app.id]))
        for app in load_apps().values()
        if source_present(source, app)
    }


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("check",))
    parser.add_argument("--source", required=True, type=Path)
    args = parser.parse_args(argv)
    try:
        print(json.dumps(check(args.source.resolve(strict=True))))
    except (
        OSError,
        ValueError,
        KeyError,
        TypeError,
        subprocess.CalledProcessError,
    ) as error:
        print(f"error: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
