"""Verify a generated app project or prepare it for ad hoc signing."""

import argparse
from dataclasses import dataclass
from datetime import datetime, timezone
import json
import os
from pathlib import Path
import plistlib
import re
import stat
import subprocess
import sys

from Tools.InstallerKit.installer_apps import (
    ArchiveProduct,
    ROOT,
    checkout_reader,
    registration,
    registrations,
    signing_product,
)
from Tools.InstallerKit.signing_profiles import (
    ProfileError,
    validate_profiles,
    write_export_options,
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
        if not isinstance(descriptor.get(key), str) or not descriptor[key].strip():
            raise ValueError(f"{app.id}: expected a {key}")
    targets = descriptor.get("targets")
    if not isinstance(targets, list) or not targets:
        raise ValueError(f"{app.id}: expected at least one signing target")
    overrides = {}
    for target in targets:
        if not isinstance(target, dict):
            raise ValueError(f"{app.id}: expected a signing target object")
        name, key = target.get("name"), target.get("environment_key")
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

    required = descriptor.get("required_settings")
    if not isinstance(required, dict) or not all(
        isinstance(key, str) and key and isinstance(value, str)
        for key, value in required.items()
    ):
        raise ValueError(f"{app.id}: expected required_settings with string values")
    if SIGNING_SETTINGS.intersection(required):
        raise ValueError(
            f"{app.id}: required_settings cannot override signing settings"
        )
    return Project(
        product, descriptor["scheme"], descriptor["configuration"], overrides, required
    )


def source_present(source, app):
    """Registration validates the relative path. Only an absent component means skip."""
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


def checked_identifiers(project, rows, *, team=None, profiles=None):
    identifiers = {}
    for row in rows:
        name = row["target"]
        if name not in project.overrides or name in identifiers:
            raise ValueError(f"Unexpected or repeated signing target: {name}")
        settings = row["buildSettings"]
        if not isinstance(settings, dict):
            raise ValueError(f"{name}: expected build settings")
        expected = project.required_settings.copy()
        if team is not None:
            expected["DEVELOPMENT_TEAM"] = team
        if profiles is not None:
            profile = profiles[name]
            expected.update(
                PRODUCT_BUNDLE_IDENTIFIER=profile.bundle_id,
                PROVISIONING_PROFILE_SPECIFIER=profile.uuid,
                CODE_SIGN_STYLE="Manual",
            )
        elif team is not None and settings.get("PROVISIONING_PROFILE_SPECIFIER"):
            # Nested mise calls can restore an override from the source checkout
            # even after resolve removed it from the inherited environment.
            raise ValueError(
                f"{name}: clear {project.overrides[name]} and any fixed profile "
                "specifier in the source checkout before signing"
            )
        for key, value in expected.items():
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


def xcode(source, *arguments, env):
    output = subprocess.check_output(
        ["mise", "exec", "--", "xcodebuild", "-json", *arguments], cwd=source, env=env
    )
    return json.loads(output)


def inspect_project(source, project, *, env=None, team=None, profiles=None):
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
        env=env,
    )
    identifiers = checked_identifiers(project, rows, team=team, profiles=profiles)
    listing = xcode(source, "-list", "-workspace", workspace, env=env)
    schemes = listing["workspace"]["schemes"]
    if not isinstance(schemes, list) or project.scheme not in schemes:
        raise ValueError(f"Missing scheme {project.scheme} in {workspace.name}")
    return identifiers


def check(source, controller=ROOT):
    read = checkout_reader(controller)
    identifiers = {}
    for entry in registrations(read).values():
        app = entry.app
        # Settings can land before the app. Only target inspection needs source.
        project = registered_project(app, entry.signing(read))
        if source_present(source, app):
            identifiers[app.id] = inspect_project(source, project)
    return identifiers


def generate(source, project, team, profiles=None):
    # Never let a previous manual override choose the identifiers sent to Match.
    env = os.environ.copy()
    for target, key in project.overrides.items():
        if profiles is None:
            env.pop(key, None)
        else:
            env[key] = profiles[target].uuid
    subprocess.run(
        ["./xcode", "--no-open"], cwd=source, env=env, stdout=sys.stderr, check=True
    )
    return inspect_project(source, project, env=env, team=team, profiles=profiles)


def decode_profile(target, path):
    # Both streams and the command line can contain private signing material.
    try:
        result = subprocess.run(
            ["security", "cms", "-D", "-i", path], capture_output=True, check=True
        )
        data = plistlib.loads(result.stdout)
        if not isinstance(data, dict):
            raise ValueError
        return data
    # Malformed plist encodings and dates can raise different exceptions that
    # quote private decoder output. No diagnostic from this boundary is safe.
    except Exception:
        raise ProfileError(f"{target}: could not decode provisioning profile") from None


def prepare(source, project, team, requests, directory):
    if not isinstance(requests, dict) or requests.keys() != project.overrides.keys():
        raise ValueError("Expected one profile request for each signing target")
    decoded = {}
    for name, request in requests.items():
        path = request["path"]
        if not isinstance(path, str) or not Path(path).is_absolute():
            raise ValueError(f"{name}: expected an absolute provisioning profile path")
        decoded[name] = decode_profile(name, path)
    profiles = validate_profiles(decoded, team, datetime.now(timezone.utc))
    for name, profile in profiles.items():
        # Agreement between a different profile and a regenerated project would
        # otherwise let both replace the original request.
        if profile.bundle_id != requests[name]["bundle"]:
            raise ProfileError(
                f"{name}: profile does not match the requested bundle ID"
            )
    generate(source, project, team, profiles)
    export = directory / "ExportOptions.plist"
    write_export_options(export, profiles, project.product.icloud_environment)
    return {
        "workspace": str(source / "StuffApps.xcworkspace"),
        "scheme": project.scheme,
        "configuration": project.configuration,
        "product": project.product.name,
        "export_options": str(export),
    }


def execute(args):
    source = args.source.resolve(strict=True)
    if args.command == "check":
        return check(source)
    read = checkout_reader()
    entry = registration(args.app, read)
    app = entry.app
    if not source_present(source, app):
        raise ValueError(f"{app.id}: missing requested app source")
    project = registered_project(app, entry.signing(read))
    team = os.environ.get("TUIST_DEVELOPMENT_TEAM", "")
    if not re.fullmatch(r"[A-Z0-9]{10}", team):
        raise ValueError(
            "Set a valid Apple Developer team with ./xcode --team-id TEAM --no-open"
        )
    if args.command == "resolve":
        return generate(source, project, team)
    return prepare(
        source, project, team, json.load(sys.stdin), args.directory.resolve(strict=True)
    )


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    check_parser = commands.add_parser(
        "check", help="Inspect already generated projects"
    )
    resolve = commands.add_parser(
        "resolve", help="Generate and resolve target bundle IDs"
    )
    prepare_parser = commands.add_parser(
        "prepare", help="Read Match results on stdin and verify regeneration"
    )
    for command in (check_parser, resolve, prepare_parser):
        command.add_argument("--source", required=True, type=Path)
    for command in (resolve, prepare_parser):
        command.add_argument("--app", required=True)
    prepare_parser.add_argument("--directory", required=True, type=Path)
    args = parser.parse_args(argv)
    try:
        print(json.dumps(execute(args)))
    except subprocess.CalledProcessError as error:
        return error.returncode if error.returncode > 0 else 1
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f"error: {error}", file=sys.stderr)
        if isinstance(error, ProfileError):
            print(
                f"Refresh signing assets locally with ./signing refresh --app {args.app} --source DIR. "
                "Use a checkout of the same source revision for DIR.",
                file=sys.stderr,
            )
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
