"""Check generated actions and inspect the products Xcode actually emitted."""

from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import plistlib
import subprocess
from xml.etree import ElementTree as ET

from Tools.Apple import artifacts, xcode
from Tools.Apple.artifacts import unique

APPS = "Stuff-iOS-Apps"


def check_actions(root, schemes, apps):
    directory = root / xcode.WORKSPACE / "xcshareddata/xcschemes"
    for index, (scheme, tests) in enumerate((schemes or {APPS: set()}).items()):
        action = ET.parse(directory / (scheme + ".xcscheme"))

        def targets(section):
            values = set()
            for entry in action.findall(section):
                if (
                    entry.get("skipped", "NO") != "NO"
                    or entry.get("buildForTesting", "YES") != "YES"
                    or entry.find("SkippedTests") is not None
                    or entry.find("SelectedTests") is not None
                ):
                    raise ValueError(f"Filtered test action in {scheme}")
                [ref] = entry.findall("BuildableReference")
                project = Path(
                    ref.attrib["ReferencedContainer"].removeprefix("container:")
                ).parent
                target = f"{project}/{ref.attrib['BlueprintName']}"
                if target in values:
                    raise ValueError(f"Duplicate action for {target}")
                values.add(target)
            return values

        built = targets("./BuildAction/BuildActionEntries/BuildActionEntry")
        tested = targets("./TestAction/Testables/TestableReference")
        if tested != tests or built != tests | (apps if index == 0 else set()):
            raise ValueError(
                f"Generated {scheme} does not match requested build and test targets"
            )


def build_apps(directory, session):
    scheme = xcode.Scheme(APPS)
    session.logged(
        [
            "mise",
            "exec",
            "--",
            "tuist",
            "xcodebuild",
            "build",
            *scheme.derived_args(
                "generic/platform=iOS Simulator", directory / "DerivedData"
            ),
            "-configuration",
            "Debug",
            "ARCHS=arm64",
            "ONLY_ACTIVE_ARCH=YES",
        ],
        session.work / "apps-build.log",
        "build",
        APPS,
    )


def extension_hosts(objects):
    """Map an extension's product reference to the app that embeds it."""
    hosts = {}
    for target in objects.values():
        if target["isa"] != "PBXNativeTarget":
            continue
        name = Path(objects[target["productReference"]]["path"])
        if name.suffix != ".app":
            continue
        for phase_id in target["buildPhases"]:
            phase = objects[phase_id]
            # Xcode's Copy Files destination 13 is the app's PlugIns directory.
            if (
                phase["isa"] != "PBXCopyFilesBuildPhase"
                or phase["dstSubfolderSpec"] != "13"
            ):
                continue
            for file in phase["files"]:
                reference = objects[file]["fileRef"]
                if reference in hosts:
                    raise ValueError(
                        f"Multiple hosts embed {objects[reference]['path']}"
                    )
                hosts[reference] = name.name
    return hosts


def declared_products(root, required):
    """Read Debug overrides from the generated projects, including build-only apps."""
    products = {}
    hosts = {}
    for folder in {key.split("/")[0] for key in required}:
        [file] = (root / folder).glob("*.xcodeproj/project.pbxproj")
        objects = json.loads(
            subprocess.check_output(["plutil", "-convert", "json", "-o", "-", file])
        )["objects"]
        embedded = extension_hosts(objects)
        for target in objects.values():
            if target["isa"] != "PBXNativeTarget":
                continue
            key = f"{folder}/{target['name']}"
            if key not in required:
                continue
            configs = objects[target["buildConfigurationList"]]["buildConfigurations"]
            [settings] = [
                objects[k]["buildSettings"]
                for k in configs
                if objects[k]["name"] == "Debug"
            ]
            name = Path(objects[target["productReference"]]["path"])
            products[key] = {
                "bundleId": settings["PRODUCT_BUNDLE_IDENTIFIER"],
                "productName": name.stem,
                "product": {
                    ".app": "app",
                    ".appex": "app_extension",
                    ".xctest": "unit_tests",
                }[name.suffix],
            }
            if name.suffix == ".xctest":
                hosts[key] = Path(settings["TEST_HOST"]).parts[1]
            elif name.suffix == ".appex":
                hosts[key] = embedded[target["productReference"]]
    if products.keys() != required:
        raise ValueError("Missing declared iOS product")
    return products, hosts


def inspect(root, directory, *, required, schemes, commit):
    products, hosts = declared_products(root, required)
    folder = directory / artifacts.BUILT_PRODUCTS
    identifiers = {p["bundleId"]: k for k, p in products.items()}
    seen = set()
    for app in folder.glob("*.app"):
        for path in (
            app,
            *sorted((app / "PlugIns").glob("*.appex")),
            *sorted((app / "PlugIns").glob("*.xctest")),
        ):
            info = plistlib.loads((path / "Info.plist").read_bytes())
            key = identifiers.get(info["CFBundleIdentifier"])
            kind = {".app": "app", ".appex": "app_extension", ".xctest": "unit_tests"}[
                path.suffix
            ]
            if (
                key is None
                or key in seen
                or path.resolve() != path
                or path.stem != products[key]["productName"]
                or kind != products[key]["product"]
                or not (path / info["CFBundleExecutable"]).is_file()
            ):
                raise ValueError(f"Unexpected iOS product at {path}")
            seen.add(key)
            # The planner used the complete Tuist graph. Report the actual
            # containing app even when two valid hosts were built together.
            if path == app:
                app_key = key
            else:
                products[key]["host"] = app_key
            if key in hosts and hosts[key] != app.name:
                raise ValueError(
                    f"Wrong host for {key}. Expected {hosts[key]}, found {app.name}"
                )
            # Both stamps are part of Where's product contract even if the
            # build phase responsible for writing them was accidentally removed.
            if key == "Apps/Where" and any(
                info.get(k) != v
                for k, v in {
                    "WhereGitSHA": commit[:12],
                    "InstallerGitSHA": commit,
                    "WhereGitStatus": "clean",
                    "InstallerGitStatus": "clean",
                }.items()
            ):
                raise ValueError(f"Stale or dirty revision in {key}")
    if seen != required:
        raise ValueError(f"Missing iOS products: {sorted(required - seen)}")
    if schemes:
        manifest = artifacts.load_and_validate(directory)
        if manifest.paths.keys() != schemes.keys():
            raise ValueError("Unexpected built schemes")
        for scheme, tests in schemes.items():
            action = plistlib.loads(manifest.paths[scheme].read_bytes())
            action.pop("__xctestrun_metadata__")
            actual = unique(
                f"{Path(t['BlueprintProviderRelativePath']).parent}/{t['BlueprintName']}"
                for t in action.values()
            )
            if tests != actual:
                raise ValueError(f"Incomplete compiled test action for {scheme}")
            for key in tests:
                row = action[key.split("/")[1]]
                if (
                    row.get("OnlyTestIdentifiers")
                    or row.get("SkipTestIdentifiers")
                    or row["TestHostPath"] != f"__TESTROOT__/{folder.name}/{hosts[key]}"
                    or row["TestBundlePath"]
                    != f"__TESTHOST__/PlugIns/{products[key]['productName']}.xctest"
                ):
                    raise ValueError(f"Filtered or misplaced test product for {key}")
    return products


def fingerprint(directory):
    """Bind run files, binaries and fixtures to the builder before any listing.

    A narrowed .xctestrun can hide the same cases in enumeration and execution.
    Ignore timestamps and ownership, which change during workspace transfer.
    """
    root = directory / artifacts.PRODUCTS
    result = hashlib.sha256()
    for path in sorted(root.rglob("*")):
        if path.is_symlink():
            content = b"L" + os.fsencode(os.readlink(path))
        elif path.is_dir():
            continue
        else:
            digest = hashlib.sha256()
            with path.open("rb") as stream:
                while chunk := stream.read(1024 * 1024):
                    digest.update(chunk)
            content = b"F" + digest.digest()
        result.update(
            os.fsencode(path.relative_to(root))
            + b"\0"
            + hashlib.sha256(content).digest()
        )
    return result.hexdigest()
