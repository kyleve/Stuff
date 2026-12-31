"""Verify native ownership in one prepared checkout, independently of CI selection."""

import json
import os
from pathlib import Path
import subprocess
import sys

from Tools.Apple import ios_inputs
from Tools.InstallerKit import installer_apps
from Tools.repository import checkout_files, repository_root


def product_inputs(root):
    """Ask the producers which settings and artwork they actually read."""
    inputs = set()

    def read(path):
        inputs.add(str(path))
        return installer_apps.checkout_file(root, path).read_bytes()

    for registration in installer_apps.registrations(read).values():
        registration.signing(read)
        for path in installer_apps.artwork_paths(
            registration.directory, registration.fields
        ).values():
            installer_apps.checkout_file(root, path)
            inputs.add(str(path))

    configs = subprocess.check_output(["./attribution", "--list"], cwd=root, text=True)
    inputs.update(configs.splitlines())
    return inputs


def package_inputs(checkout, native):
    """Standalone packages own inputs independently of simulator products."""
    sources, resources = set(), set()
    for path in sorted(native):
        if not path.endswith("/Package.swift") or "/Tools/Tests/Fixtures/" in path:
            continue
        directory = (checkout.root / path).parent
        package = json.loads(
            subprocess.check_output(
                [
                    "swift",
                    "package",
                    "--package-path",
                    directory,
                    "describe",
                    "--type",
                    "json",
                ],
                cwd=checkout.root,
            )
        )
        if Path(package["path"]).resolve() != directory:
            raise ValueError(f"{path}: SwiftPM described a different package")
        sources.add(path)
        for target in package["targets"]:
            for name in target["sources"]:
                source = directory / target["path"] / name
                relative = checkout.relative(source)
                if relative not in checkout.files or not source.is_file():
                    raise ValueError(f"{path}: missing or linked source {relative}")
                sources.add(relative)
            declared = {
                checkout.relative(r["path"]) for r in target.get("resources", [])
            }
            resources.update(checkout.tracked_files(path, declared))
    return sources, resources


def requires_resource(path):
    # The selector may consider any JSON or text file. Only a resource
    # declaration or a native resource location gives it a required role.
    if path.endswith(".xcstrings") or ".xcassets/" in path:
        return True
    if path.endswith((".md", "/.gitkeep")) or "/Tools/Tests/Fixtures/" in path:
        return False
    return "/Resources/" in path or "/Tests/Fixtures/" in path


def unowned_inputs(files, *, sources, readers, products):
    for path in sorted(files):
        if path.endswith(".swift"):
            if path not in sources and "/Tools/Tests/Fixtures/" not in path:
                yield (
                    path,
                    "unowned-source",
                    "Add this source to a target or move it beside the code it belongs to.",
                )
        elif path in products:
            continue
        elif "/.installerkit/" in path:
            yield (
                path,
                "unregistered-input",
                "Check app enrollment and declared artwork.",
            )
        elif path not in readers and requires_resource(path):
            yield (
                path,
                "unowned-data",
                "Declare a resource or move this input to its producer.",
            )


def check(root):
    # Use the working tree, including new sources and unstaged deletions.
    files = {p for p in checkout_files(root) if os.path.lexists(root / p)}
    native = {p for p in files if p.startswith(("Apple/", "Tools/SnapshotTests/"))}
    for path in native:
        if (root / path).is_symlink():
            raise ValueError(f"{path}: native inputs cannot be links")
    products = product_inputs(root)
    if missing := products - files:
        raise ValueError(f"Missing registered inputs: {sorted(missing)}")
    graph = ios_inputs.read_graph(
        root, files, *ios_inputs.project_descriptions(root, os.environ)
    )
    sources, resources = package_inputs(ios_inputs.Checkout(root, files), native)
    errors = list(
        unowned_inputs(
            native,
            sources=sources.union(*graph.sources.values()),
            readers=resources | graph.owners.keys(),
            products=products,
        )
    )
    for path, suite in graph.missing_suites.items():
        errors.append(
            (
                path,
                "missing-snapshot-suite",
                f"Stage {suite} or move this reference with its suite.",
            )
        )
    return errors


def main():
    try:
        errors = check(repository_root(__file__))
    except (
        OSError,
        ValueError,
        subprocess.CalledProcessError,
        ios_inputs.UnknownInput,
    ) as error:
        sys.exit(f"ownership: {error}")
    for path, rule, message in errors:
        print(f"{path}: {rule} — {message}", file=sys.stderr)
    if errors:
        sys.exit(1)
    print("Ownership checks passed.")


if __name__ == "__main__":
    main()
