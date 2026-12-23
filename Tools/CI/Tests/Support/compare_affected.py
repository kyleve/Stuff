"""Replay pinned changes against the active policy and proposed module requirements."""

from __future__ import annotations

import argparse
from collections import Counter
import fnmatch
import json
import subprocess
import sys

from Tools.CI.Sources import ci_changes, tool_consumers
from Tools.CI.Sources.ci_affected import AffectedModules
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.CI.Sources.ci_paths import HOST_FILES, direct_tool_check, tool_checks
from Tools.CI.Sources.web_selection import (
    SCOPED_LINT,
    _projects,
    _required,
    integrations,
)
from Tools.InstallerKit.Registry.Sources.installer_inputs import INSTALLER_HTML
from Tools.Pages.SiteRegistry.Sources.sites import publication_sites
from Tools.Testing.Selection.Sources import test_selection as native
from Tools.repository import (
    INSTALLER_WORKSPACE,
    git_changes,
    repository_root,
    test_group,
    workspace_test,
)


def expanded(rows, groups):
    """An aggregate row covers every runnable group for that language."""
    suites = set()
    for row in rows:
        name = row["suite"]
        language, _, rest = name.partition(":")
        if rest == "Tools/Tests":
            suites.update(
                f"{language}:group:{g}"
                for g, languages in groups.items()
                if language in languages
            )
        else:
            suites.add(name)
    return suites


def children(suites, groups, sites):
    """Expand positive obligations for comparison without assigning jobs."""
    checks = set()
    for name in suites:
        if name.startswith("group:"):
            checks.update(f"{language}:{name}" for language in groups.get(name[6:], ()))
        elif name.startswith("site:"):
            checks.update(sites.get(name[5:], ()))
        else:
            checks.add(
                {
                    "architecture": "architecture:lint",
                    "architecture rules": "architecture:rules",
                }.get(name, name)
            )
    return checks


def check_required(result, path, expected):
    """Check this path before taking the union. A second edit can mask a loss."""
    for missing in sorted(expected - result.reasons[path].keys()):
        result.violations.add(f"{path} lost {missing}")


class Comparison:
    def __init__(self, prepared):
        self.prepared = prepared
        inventory = prepared.inventory
        self.current = inventory.tree(prepared.revisions[-1])
        consumers, _, gaps, _ = tool_consumers._graph(
            inventory, prepared.revisions, set()
        )
        self.index = AffectedModules(
            inventory,
            prepared.roles,
            "worktree" if "worktree" in prepared.roles else "head",
            prepared.additions,
            web_edges=consumers.edges,
            web_gaps=gaps,
        )
        self.sites = {site["path"]: name for name, site in self.index.sites.items()}
        self.published = publication_sites(self.index.sites)
        sites = self.index.sites
        self.site_checks = _required(sites, _projects(sites)) if sites else {}

    def _positive(self, path, entry, tools, result):
        # Full assignment deliberately discards its web chains. Reconstruct
        # positive obligations from the reader evidence before that fallback.
        readers = tools["chains"][path]
        required = set(entry["chains"]) | self.prepared.additions.suites(path)
        required.update(tools["region_checks"].get(path, ()))
        if owner := test_group(path):
            required.add("group:" + owner)
            required.update(tool_checks(owner))
        if direct := direct_tool_check(path):
            required.add(direct)
        for name, script in HOST_FILES.items():
            if path == script:
                required.add(name)
        for check in entry.get("checks", ()):
            if check in ("architecture", "architecture rules"):
                required.add(check)
        if entry.get("model"):
            required.add("tla:" + entry["model"])
        if entry["kind"] != "documentation":
            required.update("site:" + site for site in entry.get("workspaces", ()))
        if entry.get("generated") == INSTALLER_HTML:
            required.add("site:" + self.sites[str(INSTALLER_WORKSPACE)])
        if ci_changes.path_inputs([path]).run_installer_preflight:
            required.update(("installer:deployed", "installer:proposed"))
        check_required(result, path, required)
        positive = required | set(tools["direct_checks"].get(path, ()))
        positive.update(
            name for name, script in HOST_FILES.items() if f"host:{script}" in readers
        )
        for label in readers:
            if label.startswith("group:") and label[6:] in tools["required"]:
                positive.add(label)
                positive.update(tool_checks(label[6:]))
            if label.startswith("workspace:") and label[10:] in self.sites:
                positive.add("site:" + self.sites[label[10:]])
        sites = {name[5:] for name in positive if name.startswith("site:")}
        positive.update(
            name.removeprefix("python:") for name in integrations(sites, self.published)
        )
        absent = positive - result.reasons[path].keys()
        if workspace_test(path):
            absent.discard("flyover:command")
        if absent:
            result.widen["full"].add(
                f"{path} has unreconciled readers: " + ", ".join(sorted(absent))
            )
        return positive

    def compare(self, changes):
        model_evidence = native.model_inputs(self.prepared, changes)
        report = native.evaluate(self.prepared, changes, model_evidence=model_evidence)
        active = report["explanation"]
        trace, tools = active["paths"], active["tools"]
        unsafe = {path for path, row in trace.items() if row.get("unsafe_mode")}
        result = self.index.select(
            changes, native=trace, unsafe=unsafe, models=model_evidence[0]
        )
        if model_evidence[1]:
            result.widen["full"].add(model_evidence[1])
        positive = set()
        for path, entry in trace.items():
            positive.update(self._positive(path, entry, tools, result))
        positive.update("group:" + group for group in tools["required"])
        positive.update("tla:" + name for name in report["tla_specs"])
        if self.prepared.fallback:
            result.widen["full"].add(self.prepared.fallback)
        result.violations.update(active["errors"])
        proposed = {suite for reasons in result.reasons.values() for suite in reasons}
        covered = expanded(active["effective"], tools["inventory"])
        # Root lint can cover a workspace without a second per-site invocation.
        # A publication group must still have its own row in effective coverage.
        covered.update(SCOPED_LINT.keys() & set(active["web"]["elsewhere"]))
        expected = children(proposed, self.index.groups, self.site_checks)
        return {
            "paths": sorted(changes),
            "additional_coverage": sorted(expected - covered),
            "active": {
                "positive": sorted(positive),
                "coverage": sorted(covered),
                "fallback": [
                    *tools["fallback"],
                    *active["web"]["fallback"],
                    *([report["fallback_reason"]] if report["fallback_reason"] else []),
                ],
                "errors": active["errors"],
                "readers": tools["chains"],
                "origins": active["origins"],
            },
            "proposed": result.json(),
            "only_active": sorted(positive - proposed),
            "only_proposed": sorted(proposed - positive),
        }


def prepare_comparison(inventory, info):
    # SwiftPM executes the checkout's package before the preview can report
    # manifest drift. Verify its bytes against the execution tree first.
    local = inventory.tree(":worktree")
    pinned = not info["includes_local_changes"]
    execution = inventory.tree(info["head_commit"]) if pinned else local
    manifest = "Package.swift"
    if (
        local.modes.get(manifest) != "100644"
        or execution.modes.get(manifest) != "100644"
        or local.read(manifest) != execution.read(manifest)
    ):
        raise ValueError("Cannot verify Package.swift against the execution tree")
    # SwiftPM can prefer a version-specific file, even an ignored local one.
    alternate = "Package@swift-*.swift"
    if any(inventory.root.glob(alternate)) or (
        pinned and fnmatch.filter(execution.modes, alternate)
    ):
        raise ValueError("Cannot verify a version-specific Swift package manifest")
    return native.prepare_selection(inventory, info, hypothetical=pinned)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "paths", nargs="*", help="One mixed hypothetical change at HEAD"
    )
    parser.add_argument(
        "--base", help="Use the real diff including staged and untracked files"
    )
    parser.add_argument(
        "--json", action="store_true", help="Emit the replay and evidence"
    )
    args = parser.parse_args()
    if args.base and args.paths:
        parser.error("Choose a Git comparison or hypothetical paths")
    if sys.platform != "darwin":
        parser.error("The complete comparison needs SwiftPM on a Mac")
    root = repository_root(__file__)
    inventory = Inventory(root)
    # Pin local observations before the diff and SwiftPM. The pinned mode
    # still uses this checkout to evaluate the execution manifest.
    inventory.tree(":worktree")
    if args.base:
        inventory.tree(":index")
    changes, info, fallback = git_changes(
        root, args.base or "HEAD", None if args.base else "HEAD"
    )
    if fallback:
        raise ValueError(fallback)
    prepared = prepare_comparison(inventory, info)
    if not prepared.native_matches:
        raise ValueError(prepared.fallback)
    replay = Comparison(prepared)
    if args.base:
        cases = [changes]
    elif args.paths:
        cases = [dict.fromkeys(args.paths, True)]
    else:
        cases = (
            {path: True}
            for path, mode in replay.current.modes.items()
            if mode != "040000"
        )
    results = [replay.compare(case) for case in cases]
    inventory.check_stable()
    counts = Counter()
    for row in results:
        counts["comparisons"] += 1
        for key in ("only_active", "only_proposed", "additional_coverage"):
            counts[key] += bool(row[key])
        counts["widen"] += bool(row["proposed"]["widen"])
        counts["violations"] += bool(row["proposed"]["violations"])
        counts["active_errors"] += bool(row["active"]["errors"])
    output = dict(version=1, versions=prepared.roles, counts=counts)
    if args.json:
        output["comparisons"] = results
    print(json.dumps(output, sort_keys=True))
    return int(bool(counts["violations"] or counts["active_errors"]))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        print(json.dumps({"version": 1, "widen": {"full": [str(error)]}}))
        sys.exit(1)
