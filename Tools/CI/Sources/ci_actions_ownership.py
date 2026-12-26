"""Read-only ownership checks on the existing GitHub macOS worker."""

from __future__ import annotations

from dataclasses import dataclass
import json
import os
from pathlib import Path
import subprocess
import sys

from Tools.repository import repository_root
from Tools.CI.Sources.ci_decision import record_actions
from Tools.CI.Sources.ci_suites import native_omissions, review_unaffected


@dataclass(frozen=True)
class Comparison:
    # None means no verdict. A preview without a verdict needs a full audit.
    violation: bool | None = None
    reason: str = "unavailable_evidence"
    scope: str = "full"


def assess(report, preview, returncode):
    info = report["explanation"] if preview else report
    if info["version"] != 1 or not isinstance(info["violation"], bool):
        return Comparison()
    if info["violation"]:
        details = json.dumps(info.get("errors", []))
        print(f"Ownership violation: {details}", file=sys.stderr)
        return Comparison(True, "invalid_policy")
    if returncode:
        return Comparison()
    scope = report["mode"] if preview else "full"
    if scope in {"affected", "empty"}:
        failures = native_omissions(report)
        if failures:
            print(f"Ownership violation: {json.dumps(failures)}", file=sys.stderr)
            return Comparison(True, "unsafe_omission")
    elif scope != "full":
        return Comparison()
    elif preview and (
        not isinstance(info.get("effective"), list)
        or info["effective"] != info.get("proposed")
    ):
        # A failed object read still lets the selector request every bundle.
        # The merge checkout needs an inventory audit to check those assignments.
        return Comparison()
    for warning in info["warnings"]:
        print(f"Ownership warning: {json.dumps(warning)}", file=sys.stderr)
    return Comparison(False, info["reason"], scope)


def record_comparison(env, preview, report, comparison):
    directory = env.get("CI_OWNERSHIP_DIR")
    if not directory:
        return
    # Only record short reason codes and path examples. The command may
    # have printed malformed output or errors containing arbitrary text.
    if not isinstance(comparison.reason, str) or len(comparison.reason) > 64:
        return
    stage = "preview" if preview else "inventory"
    paths = ()
    if isinstance(report, dict):
        candidates = report.get("gaps")
        if preview:
            candidates = report.get("unowned_paths") or report.get("changed_paths")
        if isinstance(candidates, list):
            paths = (p for p in candidates if isinstance(p, str))
    record_actions(
        Path(directory) / f"{stage}.json",
        env,
        stage=stage,
        scope=comparison.scope,
        reason=comparison.reason,
        examples=paths,
    )


def missing_consumers(root, env, info):
    """Compare Mac-discovered consumers with the pinned Linux assignment."""
    from Tools.CI.Sources.ci_routing import web_plan

    outputs = json.loads(env["CI_SELECTION"])["outputs"]
    selection = outputs.get("selection")
    if selection not in ("native", "review"):
        return []
    missing = []
    groups = outputs.get("tool_groups", "all")
    if groups != "all":
        for name in sorted(
            set(info.get("tools", {}).get("required", [])) - set(groups.split())
        ):
            missing.append(f"Missing tool group: {name}")
    sites = {
        site
        for paths in info.get("web", {}).get("chains", {}).values()
        for site in paths
    }
    if sites:
        planned = web_plan(
            root,
            base=env["CI_BASE_SHA"],
            revision=env["CI_HEAD_SHA"],
            checkout=env["GITHUB_SHA"],
            selection=selection,
        )
        for site in sorted(sites - set(planned["sites"])):
            missing.append(f"Missing web workspace: {site}")
    return missing


def allow_review_skip(root, env, report):
    from Tools.CI.Sources.ci_paths import MR_REVIEW_RUNNER

    changes = json.loads(env["CI_SELECTION"])
    outputs = changes["outputs"]
    info = report["explanation"]
    if (
        changes.get("result") == "success"
        and outputs.get("verified") == "success"
        and outputs.get("selection") == "native"
        and not info.get("warnings")
        and review_unaffected(report, info.get("paths", {}), info.get("products", []))
        and (root / MR_REVIEW_RUNNER).is_file()
        and env.get("GITHUB_OUTPUT")
    ):
        with open(env["GITHUB_OUTPUT"], "a") as output:
            print("review_unaffected=true", file=output)


def check(root, env, args):
    preview = "--dry-run" in args
    report = {}
    comparison = Comparison()
    try:
        result = subprocess.run(["./test", *args], cwd=root, stdout=subprocess.PIPE)
        report = json.loads(result.stdout)
        comparison = assess(report, preview, result.returncode)
        if preview and comparison.violation is False:
            failures = missing_consumers(root, env, report["explanation"])
            if failures:
                print(f"Ownership violation: {json.dumps(failures)}", file=sys.stderr)
                comparison = Comparison(True, "unsafe_omission")
            else:
                allow_review_skip(root, env, report)
    except (KeyError, TypeError, ValueError, OSError, subprocess.SubprocessError):
        comparison = Comparison()
        print(f"Cannot read {args[0]} result.", file=sys.stderr)
    finally:
        record_comparison(env, preview, report, comparison)
    print(f"{args[0]}: {comparison.reason}")
    return comparison.violation


def compare(root, env):
    checkout = env["GITHUB_SHA"]
    head = env["CI_HEAD_SHA"]
    base = env.get("CI_BASE_SHA")
    actual = subprocess.check_output(
        ["git", "rev-parse", "HEAD"], cwd=root, text=True
    ).strip()
    if actual != checkout:
        raise ValueError("Unexpected ownership checkout")
    changes = json.loads(env["CI_SELECTION"])
    outputs = changes["outputs"]
    inventory = (
        changes["result"] != "success"
        or outputs.get("verified") != "success"
        or outputs.get("selection") in {"full", "nightly"}
    )
    violation = False
    if base:
        # The graph belongs to the checkout. On PRs the second parent is the
        # branch head, while the prospective merge can include newer main inputs.
        if head != checkout:
            parent = subprocess.check_output(
                ["git", "rev-parse", "--verify", f"{checkout}^2"], cwd=root, text=True
            ).strip()
            if parent != head:
                raise ValueError(
                    "The event head is not the checked-out merge's PR parent"
                )
        print(f"Comparing {base} to checkout {checkout} for head {head}")
        preview = check(
            root, env, ["--dry-run", "--json", "--base", base, "--head", checkout]
        )
        if preview is None:
            print("Preview unavailable. Checking the full inventory.", file=sys.stderr)
            inventory = True
        else:
            violation = preview
    if inventory or not base:
        audit = check(root, env, ["--audit-ownership", "--json"])
        if audit is None:
            print("Cannot check the ownership inventory.", file=sys.stderr)
            return 1
        violation |= audit
    return int(violation)


if __name__ == "__main__":
    sys.exit(compare(repository_root(__file__), os.environ))
