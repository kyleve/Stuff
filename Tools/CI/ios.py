"""Explain the iOS work required between two Git revisions."""

from __future__ import annotations

import argparse
from contextlib import contextmanager
from functools import cache
import os
from pathlib import Path
import subprocess
import tempfile
from textwrap import fill

from Tools.Apple import ios_inputs
from Tools.Apple.artifacts import GROUP
from Tools.Apple.input_paths import NATIVE_ROOTS
from Tools.Apple.ios_inputs import Graph, UnknownInput
from Tools.Architecture import ownership_rules
from Tools.CI.ios_request import (
    ROOT,
    canonical,
    check_swift,
    digest,
    git,
    unchanged_checkout,
)
from Tools.repository import MOSAIC_WORKSPACE
from Tools.Testing.grouped_tests import GroupedTestSuites, only_expectations


RETAINED = (
    "Swift layout and dependencies",
    "lint",
    "architecture",
    "models",
    "tools",
    "host and web tests",
    "final verification",
)


def files_at(root, revision):
    tree = {}
    for entry in git(root, "ls-tree", "-rz", revision).split("\0"):
        if entry:
            metadata, name = entry.split("\t", 1)
            tree[name] = metadata
    return tree


def outside_native(name):
    # The producer is isolated from other workspaces. Even these files must
    # still be absent from both graphs before a build can be omitted.
    path = Path(name)
    if name.startswith("Plans/"):
        return path.suffix in {".md", ".svg"}
    if path.is_relative_to(MOSAIC_WORKSPACE):
        relative = path.relative_to(MOSAIC_WORKSPACE)
        return (
            relative.parts[:1] in (("src",), ("tests",), ("docs",))
            or relative.suffix == ".md"
        )
    return False


def policy(name, *, executable):
    path = Path(name)
    if len(path.parts) == 1:
        return "root command" if executable else "root input"
    if executable:
        return "executable"
    if path.name in {
        "Package.swift",
        "Project.swift",
        "Workspace.swift",
        "Tuist.swift",
    }:
        return "project manifest"
    if outside_native(name):
        return None
    if name.startswith(NATIVE_ROOTS) and path.suffix in {
        ".swift",
        ".xcstrings",
        ".json",
        ".png",
        ".twkb",
        ".csv",
        ".geojson",
        ".jpg",
        ".svg",
        ".txt",
    }:
        return None
    return "tool, configuration or unsupported input"


def changes(base, merge):
    return sorted(
        name for name in base.keys() | merge.keys() if base.get(name) != merge.get(name)
    )


def preflight(base, merge):
    """Use Git data alone. Never run a changed manifest to decide if it matters."""
    paths = changes(base, merge)
    if not paths:
        return "empty diff"
    for name, entry in (*base.items(), *merge.items()):
        if not entry.startswith(("100644 blob ", "100755 blob ")):
            return f"link or special entry: {name}"
    reasons = set()
    for name in paths:
        executable = any(
            tree.get(name, "").startswith("100755 ") for tree in (base, merge)
        )
        if reason := policy(name, executable=executable):
            reasons.add(f"{reason}: {name}")
    return ", ".join(sorted(reasons))


def full(reason, paths=()):
    return {"mode": "full", "reason": reason, "paths": list(paths)}


def select(before: Graph, after: Graph, base, merge, *, isolated):
    """Walk consumers on each side. Only walk build prerequisites on the merge."""
    paths = changes(base, merge)
    if not paths:
        return full("empty diff")
    # Edited manifests already took the full path. New edges here mean an
    # undeclared input changed the declarations themselves.
    if before.links != after.links:
        return full("Undeclared dependency change", paths)
    # An app copying a misplaced source does not prove which tests the old
    # tree should have run. Let a removal or move repair it under full CI.
    for path in paths:
        if (
            path.startswith(NATIVE_ROOTS)
            and path.endswith(".swift")
            and path in base
            and path not in merge
            and path not in before.source_owners
        ):
            return full(f"No compiler owner for removed source: {path}", paths)
    chains = {}
    needed = set()
    group_edits = set()
    for side, graph, tree in (("base", before, base), ("merge", after, merge)):
        for name, readers in graph.consumers(paths).items():
            if name not in tree:
                continue
            consumers = graph.outputs & readers.keys()
            if not consumers and (readers or not outside_native(name)):
                return full(f"No confirmed iOS readers for {name} on {side}", paths)
            chains.setdefault(name, {})[side] = [readers[n] for n in sorted(consumers)]
            needed.update(consumers)
            if GROUP in readers or graph.grouped & consumers:
                group_edits.add(name)
    if not needed <= after.outputs or before.grouped != after.grouped:
        return full("A required product or group changed identity", paths)
    if before.configuration != after.configuration:
        return full("Evaluated native build settings or actions changed", paths)
    unchanged = (before.owners.keys() | after.owners.keys()) - set(paths)
    if (
        before.products != after.products
        or before.apps != after.apps
        or before.units != after.units
        or before.images != after.images
        or any(before.input_roles(p) != after.input_roles(p) for p in unchanged)
    ):
        return full("Native inventory changed outside the edited inputs", paths)

    reason = "Both trees account for all edited inputs"
    if group_edits:

        def private_source(path):
            # Even a single expectation edit changes shared fixture bytes
            # if the target also copies the file into the grouped bundle.
            owners = before.owners.get(path, set())
            members = owners - {GROUP}
            return (
                len(members) == 1
                and members <= before.grouped
                and before.source_owners.get(path) == owners
                and path not in before.resource_owners
                and before.input_roles(path) == after.input_roles(path)
            )

        if all(map(private_source, group_edits)) and isolated(sorted(group_edits)):
            reason = "Only isolated expectations changed in the shared module"
        else:
            needed.update(after.grouped)
            reason = "Shared test module may have additional readers. Run every member"

    def inputs(graph, tree):
        return digest(
            {
                name: [tree[name], sorted(readers)]
                for name, readers in graph.owners.items()
            }
        )

    if needed == after.outputs:
        return dict(full("All products are affected", paths), chains=chains)
    signatures = [inputs(before, base), inputs(after, merge)]
    if not needed and signatures[0] != signatures[1]:
        return full("Cannot prove identical native inputs", paths)
    build = after.build(needed)
    omitted = after.outputs - needed - build.keys()
    compiled_only = omitted & after.grouped if GROUP in build else set()
    return {
        "mode": "focused" if needed else "empty",
        "reason": reason,
        "paths": paths,
        "chains": chains,
        "apps": sorted(build.keys() & after.apps),
        "units": sorted(needed & after.units),
        "images": sorted(needed & after.images),
        # A build can need the WebKit fixture through a prerequisite. Follow
        # the producer's lockfile edge instead of naming a particular bundle.
        "installNpm": bool(build.keys() & after.owners.get("package-lock.json", set())),
        "products": {
            name: after.products[name]
            for name in sorted(build.keys() & after.products.keys())
        },
        "prerequisites": sorted(build.keys() - after.products.keys()),
        "compiledOnly": sorted(compiled_only),
        "omitted": {
            "apps": sorted(omitted & after.apps),
            "units": sorted((omitted & after.units) - compiled_only),
            "images": sorted(omitted & after.images),
        },
        "inputs": signatures,
    }


@contextmanager
def checkout(root, revision):
    with tempfile.TemporaryDirectory(prefix="native-") as temporary:
        clone = Path(temporary).resolve() / "Stuff"
        git(root, "clone", "-q", "--no-checkout", "--shared", str(root), str(clone))
        git(
            clone,
            "-c",
            "core.hooksPath=/dev/null",
            "checkout",
            "-q",
            "--detach",
            revision,
        )
        yield clone


def evaluate(root, revision, files):
    environment = dict(
        os.environ,
        MISE_TRUSTED_CONFIG_PATHS=str(root),
        MISE_NO_HOOKS="1",
        MISE_AUTO_INSTALL="0",
    )
    with unchanged_checkout(root, revision):
        subprocess.run(
            ["/bin/bash", ROOT / "Tools/Apple/install-packages.sh"],
            cwd=root,
            env=environment,
            check=True,
            stdout=subprocess.DEVNULL,
        )
        return ios_inputs.export(root, files, environment)


def predict(root, base, merge, *, prepare=None, swift_checks=False):
    """The same Git decision precedes local evaluation and CI-only preparation."""
    trees = [files_at(root, ref) for ref in (base, merge)]
    if reason := preflight(*trees):
        return full(reason, changes(*trees))
    # Preflight already widened any edit to the exception file itself. Read
    # its unchanged blob once, including paths removed on the proposed side.
    if ownership_rules.CONFIG in trees[0]:
        paths = changes(*trees)
        try:
            data = git(root, "cat-file", "blob", f"{base}:{ownership_rules.CONFIG}")
            entries = ownership_rules.exceptions(
                data.encode(), trees[0].keys() | trees[1].keys()
            )
        except ValueError as error:
            return full(f"Invalid ownership exceptions: {error}", paths)
        if affected := {path for path, _ in entries}.intersection(paths):
            return full(f"Ownership exception: {min(affected)}", paths)
    if prepare:
        prepare()
    try:
        with checkout(root, base) as left, checkout(root, merge) as right:
            # The checkouts share SwiftPM's cache. Concurrent cold installs can
            # both try to create the same SwiftSyntax prebuilt manifest.
            before = evaluate(left, base, trees[0])
            after = evaluate(right, merge, trees[1])

            @cache
            def merge_suites():
                return GroupedTestSuites.from_repository(right)

            def isolated(paths):
                return (
                    only_expectations(left, right, paths)
                    and GroupedTestSuites.from_repository(left) == merge_suites()
                )

            work = select(before, after, *trees, isolated=isolated)
            if work["mode"] == "empty" and swift_checks:
                work["swiftChecks"] = check_swift(right)
            if GROUP in work.get("products", {}):
                work["owners"] = merge_suites().owners
            return work
    except UnknownInput as error:
        return full(str(error), changes(*trees))


def describe(label, items):
    return fill(
        ", ".join(items) or "none",
        width=96,
        initial_indent=f"{label:<18}",
        subsequent_indent=" " * 18,
        break_long_words=False,
        break_on_hyphens=False,
    )


def explain(work):
    yield f"iOS {work['mode']} · {work['reason']}"
    if work["mode"] == "full":
        yield "Build all iOS products and run all unit and image bundles."
    elif work["mode"] == "empty":
        yield "Native inputs are identical. Skip all iOS builds and tests."
    else:
        if work["installNpm"]:
            yield "Install the locked npm dependencies for the site fixtures."
        for app in work["apps"]:
            yield f"Build {app}"
            for name, product in work["products"].items():
                if product.get("host") == app:
                    yield f"  Embed {name}"
        yield describe("Run units", work["units"])
        yield describe("Run snapshots", work["images"])
        if work["compiledOnly"]:
            yield f"These siblings share {GROUP}. Their tests are unaffected."
            yield describe("Compile only", work["compiledOnly"])
        yield describe("Build inputs", work["prerequisites"])
        if any(work["omitted"].values()):
            yield "Neither revision connects the edited files to these other targets."
            for kind, targets in work["omitted"].items():
                if targets:
                    yield describe("Omit " + kind, targets)
    yield describe("CI retains", RETAINED)

    for path in work["paths"]:
        yield path
        sides = work.get("chains", {}).get(path, {})
        if "base" in sides and sides["base"] == sides.get("merge"):
            sides = {"base + merge": sides["base"]}
        for side, chains in sides.items():
            for chain in chains or [["no native reader"]]:
                yield f"  {side:<14}" + " → ".join(chain)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=["plan"])
    parser.add_argument("--base", required=True)
    parser.add_argument("--merge", required=True)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    base, merge = [
        git(
            ROOT, "rev-parse", "--verify", "--end-of-options", ref + "^{commit}"
        ).strip()
        for ref in (args.base, args.merge)
    ]
    work = predict(ROOT, base, merge)
    request = {"event": "local", "base": base, "merge": merge, "work": work}
    args.out.write_bytes(canonical(request))
    print(
        f"Local prediction for {base} → {merge}. Request {digest(request)}",
        *explain(work),
        sep="\n",
    )


if __name__ == "__main__":
    main()
