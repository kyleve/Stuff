"""Explain the iOS work required between two Git revisions."""

from __future__ import annotations

import argparse
from concurrent.futures import ThreadPoolExecutor
from contextlib import contextmanager
from functools import cache
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

from Tools.Apple import ios_inputs
from Tools.Apple.ios_inputs import GROUP, Graph, UnknownInput
from Tools.repository import MOSAIC_WORKSPACE, repository_root
from Tools.Testing.grouped_tests import GroupedTestSuites, only_expectations


ROOT = repository_root(__file__)
RETAINED = "Swift layout and dependencies, lint, architecture, models, tools, host and web tests, final verification"


def canonical(value):
    return json.dumps(
        value, sort_keys=True, separators=(",", ":"), allow_nan=False
    ).encode()


def digest(value):
    return hashlib.sha256(canonical(value)).hexdigest()


def git(root, *args):
    return subprocess.check_output(
        ["git", "--no-replace-objects", *args],
        cwd=root,
        text=True,
        env=dict(os.environ, GIT_LFS_SKIP_SMUDGE="1"),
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


def policy(name):
    path = Path(name)
    if len(path.parts) == 1:
        return "root command" if not path.suffix else "root input"
    if path.name in {
        "Package.swift",
        "Project.swift",
        "Workspace.swift",
        "Tuist.swift",
    }:
        return "project manifest"
    if outside_native(name):
        return None
    if name.startswith(("Apple/", "Tools/SnapshotTests/")) and path.suffix in {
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
        reason = policy(name)
        if reason or any(
            tree.get(name, "").startswith("100755 ") for tree in (base, merge)
        ):
            reasons.add(f"{reason or 'executable'}: {name}")
    return ", ".join(sorted(reasons))


def full(reason, paths=()):
    return {"mode": "full", "reason": reason, "paths": list(paths)}


def select(before: Graph, after: Graph, base, merge, *, isolated):
    """Walk consumers on each side. Only walk build prerequisites on the merge."""
    paths = changes(base, merge)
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
        or any(before.owners.get(p) != after.owners.get(p) for p in unchanged)
    ):
        return full("Native inventory changed outside the edited inputs", paths)

    reason = "Both trees account for all edited inputs"
    if group_edits:
        # A shared resource, helper or state change can affect any member.
        owners = [
            g.owners.get(p, set()) - {GROUP}
            for p in group_edits
            for g in (before, after)
        ]
        if (
            all(len(o) == 1 and o <= after.grouped for o in owners)
            and all(before.owners.get(p) == after.owners.get(p) for p in group_edits)
            and isolated(sorted(group_edits))
        ):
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

    if not needed and (
        not paths
        or inputs(before, base) != inputs(after, merge)
        or before.links != after.links
    ):
        return full("Cannot prove identical native inputs", paths)
    if needed == after.outputs:
        return full("All products are affected", paths)
    build = after.build(needed)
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
        "prerequisites": sorted(build.keys() - needed),
        "omitted": sorted(after.outputs - needed - build.keys()),
        "inputs": [inputs(before, base), inputs(after, merge)],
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
    subprocess.run(
        ["/bin/bash", ROOT / "Tools/Apple/install-packages.sh"],
        cwd=root,
        env=environment,
        check=True,
        stdout=subprocess.DEVNULL,
    )
    graph = ios_inputs.export(root, files, environment)
    if git(root, "rev-parse", "HEAD").strip() != revision or git(
        root, "status", "--porcelain", "--untracked-files=no"
    ):
        raise ValueError(f"Checkout or resolved pins changed while reading {revision}")
    return graph


def predict(root, base, merge, *, prepare=None, swift_checks=False):
    """The same Git decision precedes local evaluation and CI-only preparation."""
    trees = [files_at(root, ref) for ref in (base, merge)]
    if reason := preflight(*trees):
        return full(reason, changes(*trees))
    if prepare and (reason := prepare()):
        return full(reason, changes(*trees))
    try:
        with checkout(root, base) as left, checkout(root, merge) as right:
            with ThreadPoolExecutor(max_workers=2) as pool:
                before, after = pool.map(evaluate, (left, right), (base, merge), trees)
            # Changed manifests already took the full path. A change in links
            # here would mean a second, undeclared input to the declarations.
            if before.links != after.links:
                return full("Undeclared dependency change", changes(*trees))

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


def check_swift(root):
    commands = {
        "layout": [sys.executable, "-B", "-m", "Tools.Architecture.swift_layout_lint"],
        "implicit": [
            "mise",
            "exec",
            "--",
            "tuist",
            "inspect",
            "dependencies",
            "--only",
            "implicit",
        ],
    }
    for command in commands.values():
        subprocess.run(
            command,
            cwd=root,
            env=dict(os.environ, MISE_TRUSTED_CONFIG_PATHS=str(root)),
            check=True,
        )
    return list(commands)


def explain(work):
    yield f"iOS {work['mode']}: {work['reason']}"
    for path in work["paths"]:
        yield path
        for side, chains in work.get("chains", {}).get(path, {}).items():
            yield f"  {side}: " + (
                "; ".join(" → ".join(chain) for chain in chains) or "no native reader"
            )
    if work["mode"] == "full":
        yield "Build all iOS products and run all unit and image bundles. Omit nothing."
    else:
        if work["installNpm"]:
            yield "Install the locked npm dependencies for the site fixtures."
        for key in ("apps", "products", "units", "images", "prerequisites", "omitted"):
            yield f"{key}: " + (", ".join(work[key]) or "none")
    yield f"Retain: {RETAINED}"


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
