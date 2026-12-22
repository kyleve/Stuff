"""Read-only ownership checks on the existing GitHub macOS worker."""

import json
import os
import subprocess
import sys

from Tools.repository import repository_root
from Tools.CI.ci_suites import native_omissions


def check(root, args):
    """Return a proven violation, a completed comparison, or unavailable evidence."""
    result = subprocess.run(
        ["./test", *args], cwd=root, stdout=subprocess.PIPE, text=True
    )
    try:
        report = json.loads(result.stdout)
        info = report["explanation"] if "--dry-run" in args else report
        if info["version"] != 1 or not isinstance(info["violation"], bool):
            return None
        if info["violation"]:
            details = json.dumps(info.get("errors", []))
            print(f"Ownership violation: {details}", file=sys.stderr)
            return True
        if result.returncode:
            return None
        if "--dry-run" in args and report["mode"] in {"affected", "empty"}:
            failures = native_omissions(report)
            if failures:
                print(f"Ownership violation: {json.dumps(failures)}", file=sys.stderr)
                return True
        print(f"{args[0]}: {info['reason']}")
        for warning in info["warnings"]:
            print(f"Ownership warning: {json.dumps(warning)}", file=sys.stderr)
        return False
    except (KeyError, TypeError, ValueError):
        return None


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
            root, ["--dry-run", "--json", "--base", base, "--head", checkout]
        )
        if preview is None:
            print("Preview unavailable. Checking the full inventory.", file=sys.stderr)
            inventory = True
        else:
            violation = preview
    if inventory or not base:
        audit = check(root, ["--audit-ownership", "--json"])
        if audit is None:
            print("Cannot check the ownership inventory.", file=sys.stderr)
            return 1
        violation |= audit
    return int(violation)


if __name__ == "__main__":
    sys.exit(compare(repository_root(__file__), os.environ))
