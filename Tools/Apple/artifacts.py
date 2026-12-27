"""Build, verify and enumerate iOS products shared by several CI workers."""

from __future__ import annotations

import argparse
from dataclasses import dataclass
import json
import os
from pathlib import Path
import platform
import subprocess
import sys

from Tools.Apple import xcode
from Tools.Apple.xcode import Scheme
from Tools.Testing.grouped_tests import GroupedTestSuites

UNIT = "Stuff-iOS-Tests"
FULL = "Stuff-iOS-FullTests"
SNAPSHOTS = "StuffSnapshotTests"

FORMAT_VERSION = 2


def command_output(*command):
    return subprocess.run(
        command, capture_output=True, check=True, text=True
    ).stdout.strip()


def environment_metadata():
    xcode_lines = command_output("xcodebuild", "-version").splitlines()
    build_line = next(line for line in xcode_lines if line.startswith("Build version "))
    metadata = {
        "checkout": str(xcode.ROOT),
        "commit": command_output("git", "rev-parse", "HEAD"),
        "xcodeBuild": build_line.removeprefix("Build version "),
        "sdkBuild": command_output(
            "xcrun", "--sdk", "iphonesimulator", "--show-sdk-build-version"
        ),
        "architecture": platform.machine(),
        "configuration": "Debug",
    }
    if os.environ.get("CIRCLECI") == "true":
        metadata["workflow"] = os.environ["CIRCLE_WORKFLOW_ID"]
    return metadata


def create_manifest(root, schemes, metadata=None, grouped_suite_owners=None):
    root = root.resolve()
    products_root = root / "DerivedData" / "Build" / "Products"
    built_products = products_root / "Debug-iphonesimulator"
    if not built_products.is_dir():
        raise ValueError(f"test products do not exist: {built_products}")

    resolved_schemes = {}
    for scheme in schemes:
        candidates = sorted(products_root.glob(f"{scheme}_*.xctestrun"))
        if len(candidates) != 1:
            raise ValueError(
                f"expected one .xctestrun for {scheme}, found {len(candidates)} "
                f"in {products_root}"
            )
        resolved_schemes[scheme] = str(candidates[0].relative_to(root))

    manifest = {
        "formatVersion": FORMAT_VERSION,
        "artifactRoot": str(root),
        "productsRoot": str(products_root.relative_to(root)),
        "builtProducts": str(built_products.relative_to(root)),
        "schemes": resolved_schemes,
        **(metadata or environment_metadata()),
    }
    if grouped_suite_owners is not None:
        manifest["groupedSuiteOwners"] = grouped_suite_owners
    manifest_path = root / "manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2, sort_keys=True) + "\n")
    return manifest


def load_and_validate(root, metadata=None):
    root = root.resolve()
    manifest_path = root / "manifest.json"
    try:
        manifest = json.loads(manifest_path.read_text())
    except FileNotFoundError as error:
        raise ValueError(
            f"test artifact manifest does not exist: {manifest_path}"
        ) from error
    except json.JSONDecodeError as error:
        raise ValueError(
            f"test artifact manifest is not valid JSON: {error}"
        ) from error

    if not isinstance(manifest, dict):
        raise ValueError(f"invalid test artifact manifest: {manifest_path}")
    if manifest.get("formatVersion") != FORMAT_VERSION:
        raise ValueError(
            f"unsupported test artifact formatVersion {manifest.get('formatVersion')}; "
            f"expected {FORMAT_VERSION}"
        )
    if manifest.get("artifactRoot") != str(root):
        raise ValueError(
            f"test artifacts were built at {manifest.get('artifactRoot')}; attached at {root}"
        )

    products_root_value = manifest.get("productsRoot")
    built_products_value = manifest.get("builtProducts")
    schemes = manifest.get("schemes")
    if not isinstance(products_root_value, str) or not products_root_value:
        raise ValueError("test artifact manifest has no products root")
    if not isinstance(built_products_value, str) or not built_products_value:
        raise ValueError("test artifact manifest has no built-products path")
    if not isinstance(schemes, dict) or not schemes:
        raise ValueError("test artifact manifest has no scheme mapping")

    expected = metadata or environment_metadata()
    for key, value in expected.items():
        if manifest.get(key) != value:
            raise ValueError(
                f"test artifact {key} is {manifest.get(key)!r}; current value is {value!r}"
            )

    products_root = (root / products_root_value).resolve()
    built_products = (root / built_products_value).resolve()
    for name, path in (
        ("products root", products_root),
        ("built products", built_products),
    ):
        if not path.is_relative_to(root):
            raise ValueError(f"test {name} path leaves the artifact root: {path}")
        if not path.is_dir():
            raise ValueError(f"test {name} do not exist: {path}")
    for scheme, relative_path in schemes.items():
        if not isinstance(scheme, str) or not isinstance(relative_path, str):
            raise ValueError("test artifact scheme mapping must contain string paths")
        path = (root / relative_path).resolve()
        if not path.is_relative_to(root):
            raise ValueError(f"test run path leaves the artifact root: {path}")
        if not path.is_file():
            raise ValueError(f"test run file for {scheme} does not exist: {path}")
    return manifest


@dataclass(frozen=True)
class Product:
    scheme: Scheme
    path: Path


def resolve(
    root: Path, requests: tuple[Scheme, ...], metadata=None
) -> tuple[Product, ...]:
    """Resolve every request, including grouped filters, from one verified manifest."""
    root = root.resolve()
    manifest = load_and_validate(root, metadata)
    paths = manifest["schemes"]
    products = []
    for request in requests:
        name, identifiers = request.name, request.identifiers
        # A focused build has individual modules. The full build groups them.
        # Both satisfy a unit request, but Xcode needs the actual suite names.
        if name == UNIT and UNIT not in paths and FULL in paths:
            name = FULL
        elif name == FULL and FULL not in paths and not identifiers and UNIT in paths:
            # A filtered FULL request names the grouped binary itself.
            # It cannot be satisfied by the individual module products.
            name = UNIT
        if name not in paths:
            raise ValueError(f"test artifact manifest has no scheme named {name}")
        if name == FULL and identifiers:
            suites = GroupedTestSuites.from_manifest(manifest)
            identifiers = tuple(suites.filters(identifiers))
        products.append(
            Product(Scheme(name, identifiers), (root / paths[name]).resolve())
        )
    return tuple(products)


def build(schemes: tuple[Scheme, ...], root: Path, session: xcode.Session) -> None:
    root.mkdir(parents=True, exist_ok=True)
    root = root.resolve()
    names = [scheme.name for scheme in schemes]
    # A failed rebuild can leave a mix of old and new products at the same SHA.
    # Retire the previous evidence before Xcode touches any of them.
    (root / "manifest.json").unlink(missing_ok=True)
    for scheme in schemes:
        session.build(scheme, "generic/platform=iOS Simulator", artifact=root)
    owners = (
        GroupedTestSuites.from_repository(xcode.ROOT).owners if FULL in names else None
    )
    create_manifest(root, names, grouped_suite_owners=owners)
    print(f"Created {root / 'manifest.json'} for {len(names)} schemes")
    size = subprocess.check_output(
        ["du", "-sk", root / "DerivedData/Build/Products"]
    ).split()[0]
    metrics = {"bytes": int(size) * 1024, "schemes": len(names)}
    print("CI_ARTIFACT " + json.dumps(metrics, separators=(",", ":")), flush=True)


def suite_identifiers(document):
    suites = set()

    def walk(node, bundle=None, suite=None):
        if isinstance(node, list):
            for child in node:
                walk(child, bundle, suite)
            return
        if not isinstance(node, dict):
            return

        identifier = str(node.get("identifier", ""))
        name = str(node.get("name", ""))
        candidate = identifier or name
        kind = node.get("kind")
        if kind == "target":
            bundle = name
            suite = None
        elif kind == "class" and bundle:
            suite = name
        elif kind == "test" and bundle and suite:
            suites.add(f"{bundle}/{suite}")
        elif candidate.endswith(".xctest"):
            bundle = candidate.removesuffix(".xctest")
            suite = None
        elif bundle and node.get("children") and candidate not in {"All tests", bundle}:
            suite = candidate.split("/")[-1]
        elif bundle and suite and not node.get("children"):
            suites.add(f"{bundle}/{suite}")

        if "children" in node:
            for child in node.get("children", []):
                walk(child, bundle, suite)
        else:
            for value in node.values():
                if isinstance(value, (dict, list)):
                    walk(value, bundle, suite)

    walk(document)
    return sorted(suites)


def enumerate_suites(
    product: Product, destination: str, session: xcode.Session, output: Path
) -> None:
    name = product.scheme.name
    raw = session.work / f"{name}-enumeration.json"
    raw.unlink(missing_ok=True)
    session.logged(
        [
            "xcodebuild",
            "test-without-building",
            "-xctestrun",
            product.path,
            "-destination",
            destination,
            "-enumerate-tests",
            "-test-enumeration-style",
            "hierarchical",
            "-test-enumeration-format",
            "json",
            "-test-enumeration-output-path",
            raw,
        ],
        session.work / f"{name}-enumeration.log",
        "enumerate",
        name,
    )
    suites = suite_identifiers(json.loads(raw.read_text()))
    if not suites:
        raise ValueError("test enumeration contained no suites")
    output.write_text("".join(f"{suite}\n" for suite in suites))
    print(f"Wrote {len(suites)} suites to {output}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description="Validate both CI schemes before simulator setup."
    )
    parser.add_argument("root", type=Path)
    args = parser.parse_args()
    try:
        manifest = load_and_validate(args.root)
        if not {FULL, SNAPSHOTS} <= manifest["schemes"].keys():
            raise ValueError(f"CI requires both {FULL} and {SNAPSHOTS}")
        print(json.dumps(manifest["schemes"], sort_keys=True))
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        sys.exit(f"error: {error}")
