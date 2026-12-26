"""Replay pinned changes against the active policy and proposed module requirements."""

from __future__ import annotations

import argparse
from collections import Counter
import json
import os
import subprocess
import sys

from Tools.CI.Requirements.Sources.ci_affected import AffectedModules, UNAVAILABLE
from Tools.CI.Sources.ci_inventory import Inventory, comparison_versions
from Tools.CI.Sources.ci_paths import HOST_FILES, direct_tool_check, tool_checks
from Tools.CI.Sources import web_selection
from Tools.InstallerKit.Registry.Sources.installer_inputs import INSTALLER_HTML
from Tools.Pages.SiteRegistry.Sources.sites import publication_sites
from Tools.repository import (
    INSTALLER_WORKSPACE,
    git_changes,
    repository_root,
    test_group,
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


class LiveComparison:
    """Only this side of the investigation may call the active selector."""

    def __init__(self, prepared, groups):
        self.prepared = prepared
        self.groups = groups
        current = prepared.inventory.tree(prepared.revisions[-1])
        sites = current.workspaces() if "package.json" in current.modes else {}
        self.sites = {site["path"]: name for name, site in sites.items()}
        self.published = publication_sites(sites)
        self.site_checks = (
            web_selection._required(sites, web_selection._projects(sites))
            if sites
            else {}
        )

    def _positive(self, path, entry, tools):
        from Tools.CI.Sources import ci_changes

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
            name.removeprefix("python:")
            for name in web_selection.integrations(sites, self.published)
        )
        return positive

    def compare(self, changes, proposed):
        from Tools.Testing.Selection.Sources.test_selection import evaluate

        report = evaluate(self.prepared, changes)
        active = report["explanation"]
        if "tools" not in active:
            return {
                "active": {
                    "errors": [
                        *active["errors"],
                        *active["warnings"],
                        "Missing live comparison",
                    ]
                }
            }
        trace, tools = active["paths"], active["tools"]
        positive = set()
        for path, entry in trace.items():
            positive.update(self._positive(path, entry, tools))
        positive.update("group:" + group for group in tools["required"])
        positive.update("tla:" + name for name in report["tla_specs"])
        covered = expanded(active["effective"], tools["inventory"])
        # Root lint can cover a workspace without a second per-site invocation.
        # A publication group must still have its own row in effective coverage.
        covered.update(
            web_selection.SCOPED_LINT.keys() & set(active["web"]["elsewhere"])
        )
        expected = children(proposed, self.groups, self.site_checks)
        return {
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
            "only_active": sorted(positive - proposed),
            "only_proposed": sorted(proposed - positive),
        }


def replay(inventory, info, cases=None, *, candidate_only=False, fallback=""):
    """Collect the proposal in full before asking the live selector any question."""
    local = info["includes_local_changes"]
    roles, _, conflict = comparison_versions(inventory, info)
    index = AffectedModules(
        inventory, roles, "worktree" if local else "head", fallback=fallback or conflict
    )
    if cases is None:
        if not index.execution:
            raise ValueError("No execution tree to enumerate")
        cases = (
            {path: True}
            for path, mode in index.execution.modes.items()
            if mode != "040000"
        )
    results, inputs = [], []
    for changes in cases:
        inputs.append(changes)
        required = index.select(
            changes, unsafe={p for p, safe in changes.items() if not safe}
        )
        results.append({"paths": sorted(changes), "proposed": required.json()})
    execution = index.execution_inputs()
    inventory.check_stable()
    if not candidate_only:
        from Tools.Testing.Selection.Sources.test_selection import prepare_selection

        try:
            if index.package is None:
                raise ValueError("No verified SwiftPM manifest")
            prepared = prepare_selection(
                inventory,
                info,
                fallback=fallback,
                hypothetical=not local,
                package=index.package,
            )
            if not prepared.native_matches:
                raise ValueError(prepared.fallback or "Live checkout mismatch")
            live = LiveComparison(prepared, index.groups)
        except UNAVAILABLE as error:
            for row in results:
                row["active"] = {"errors": [f"Live comparison unavailable: {error}"]}
        else:
            for row, changes in zip(results, inputs):
                evidence = row["proposed"]
                suites = {
                    name
                    for part in ("reasons", "policy")
                    for items in evidence[part].values()
                    for name in items
                }
                try:
                    row.update(live.compare(changes, suites))
                except UNAVAILABLE as error:
                    row["active"] = {
                        "errors": [f"Live evaluation unavailable: {error}"]
                    }
        inventory.check_stable()
    counts = Counter()
    for row in results:
        counts["comparisons"] += 1
        for key in ("only_active", "only_proposed", "additional_coverage"):
            if key in row:
                counts[key] += bool(row[key])
        counts["widen"] += bool(row["proposed"]["widen"])
        counts["violations"] += bool(row["proposed"]["violations"])
        if "active" in row:
            counts["active_errors"] += bool(row["active"]["errors"])
    return dict(
        version=2,
        versions=roles,
        execution=execution,
        counts=counts,
        comparisons=results,
    )


def local_changes(inventory, base):
    """Keep observable local edits even if Git cannot find the requested base."""
    worktree = inventory.tree(":worktree")
    try:
        index = inventory.tree(":index")
    except (OSError, ValueError, subprocess.SubprocessError):
        # The graph records the unavailable index alongside surviving evidence.
        index = None
    changes, info, fallback = git_changes(inventory.root, base, None)
    if fallback:
        # An unmerged index also breaks a second raw comparison against HEAD.
        # Recover path names independently. None is proof of a safe shortcut.
        base = info.get("merge_base", "HEAD")
        for args in (
            ("diff", "--name-only", "--no-renames", base, "HEAD"),
            ("diff", "--cached", "--name-only", "--no-renames", "HEAD"),
            ("diff", "--name-only", "--no-renames"),
            ("ls-files", "--others", "--exclude-standard"),
        ):
            try:
                raw = subprocess.check_output(
                    ["git", *args, "-z", "--"],
                    cwd=inventory.root,
                    stderr=subprocess.PIPE,
                    timeout=30,
                )
            except (OSError, subprocess.SubprocessError):
                continue
            changes.update((os.fsdecode(p), False) for p in raw.split(b"\0") if p)
    if index:
        # A chmod can be invisible to git diff when core.filemode is false.
        for path in index.modes.keys() & worktree.modes.keys():
            if (
                index.modes[path] != worktree.modes[path]
                and worktree.modes[path] != "000000"
            ):
                changes[path] = False
    return changes, info, fallback


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "paths", nargs="*", help="One mixed hypothetical change at HEAD"
    )
    parser.add_argument(
        "--base", help="Use the real diff including staged and untracked files"
    )
    parser.add_argument(
        "--candidate-only",
        action="store_true",
        help="Compute independent requirements without live selection",
    )
    parser.add_argument(
        "--json", action="store_true", help="Emit the replay and evidence"
    )
    args = parser.parse_args()
    if args.base and args.paths:
        parser.error("Choose a Git comparison or hypothetical paths")
    root = repository_root(__file__)
    inventory = Inventory(root)
    if args.base:
        changes, info, fallback = local_changes(inventory, args.base)
        cases = [changes]
    else:
        _, info, fallback = git_changes(root, "HEAD", "HEAD")
        cases = [dict.fromkeys(args.paths, True)] if args.paths else None
    output = replay(
        inventory, info, cases, candidate_only=args.candidate_only, fallback=fallback
    )
    counts = output["counts"]
    if not args.json:
        for row in output["comparisons"]:
            for note in row["proposed"]["notes"]:
                print(note)
        output = {"version": 2, "versions": output["versions"], "counts": counts}
    print(json.dumps(output, sort_keys=True))
    return int(bool(counts["violations"] or counts["active_errors"]))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        print(json.dumps({"version": 2, "widen": {"full": [str(error)]}}))
        sys.exit(1)
