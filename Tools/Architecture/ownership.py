"""Verify native ownership in one prepared checkout, independently of CI selection."""

import json
import os
from pathlib import Path
import subprocess
import sys

from Tools.Apple import ios_inputs
from Tools.Apple.input_paths import NATIVE_ROOTS
from Tools.Architecture import ownership_rules as rules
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
                    rules.UNOWNED_SOURCE,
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
    entries = {}
    if rules.CONFIG in files:
        config = root / rules.CONFIG
        if not config.is_file() or config.resolve() != config:
            raise ValueError(f"{rules.CONFIG}: expected a regular file")
        entries = rules.exceptions(config.read_bytes(), files)
    native = {p for p in files if p.startswith(NATIVE_ROOTS)}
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
    errors.extend(rules.missing_suite(*item) for item in graph.missing_suites.items())
    return rules.report(errors, entries, staged=False)


def main():
    try:
        passed = check(repository_root(__file__))
    except (
        OSError,
        ValueError,
        subprocess.CalledProcessError,
        ios_inputs.UnknownInput,
    ) as error:
        sys.exit(f"ownership: {error}")
    if not passed:
        sys.exit(1)
    print("Ownership checks passed.")


if __name__ == "__main__":
    main()
