"""Join one full comparison at the checked-out PR head. Diagnostics only."""

import argparse
import json
import re
from pathlib import Path
import subprocess
import sys

import selection
from verify_coverage import worker_coverage

sys.path.insert(0, str(selection.ROOT))
from Tools.CI.ci_actions_evidence import validated_actions_run
from Tools.CI.ci_changes import classify_diff


def merge_tree(event, decision, checkout):
    base, head = event["base"], event["head"]
    if checkout is not None:
        # The event base is immutable, but GitHub may have built a newer
        # prospective merge. Only accept the checkout from this attempt.
        if not selection.SHA.fullmatch(checkout):
            raise ValueError("Expected the full GitHub checkout SHA")
        parents = selection.git("show", "-s", "--format=%P", checkout).split()
        if len(parents) != 2 or parents[1] != head:
            raise ValueError("GitHub checkout is not a merge of the PR head")
        base = parents[0]
        if (
            selection.git("merge-base", event["base"], base) != event["base"]
            or selection.git("merge-base", base, head) != event["merge_base"]
            or classify_diff(
                selection.ROOT, base, head, pull_request=True, checkout=checkout
            )
            != decision
        ):
            raise ValueError("GitHub checkout changed the comparison inputs")
    tree = selection.git("merge-tree", "--write-tree", "--no-messages", base, head)
    if (
        checkout is not None
        and selection.git("rev-parse", f"{checkout}^{{tree}}") != tree
    ):
        raise ValueError("GitHub checkout differs from the merge of its parents")
    return tree


def actions(event, models, run, response, checkout):
    config = json.loads(
        (selection.ROOT / "Tools/CI/ci-validation-jobs.json").read_text()
    )["github_actions"]
    decision = classify_diff(
        selection.ROOT, event["base"], event["head"], pull_request=True
    )
    if (
        run["repository"]["full_name"] != event["repository"]
        or decision.selection != "native"
        or list(decision.tla_specs) != models
    ):
        return None

    def saved(path):
        return response if "/jobs?" in path else {"workflow_runs": [run]}

    tree = merge_tree(event, decision, checkout)
    attempt = validated_actions_run(
        saved,
        int(event["pr"]),
        event["head"],
        tree,
        config,
        base_sha=event["base"],
        decision=decision,
    )
    return attempt[0] if attempt else None


def summarize(path, run, jobs, workers, checkout=None):
    builder = selection.read_record(path)
    event = builder["event"]
    full = selection.full_assignment(selection.ROOT)
    if (
        event["event"] != "pull_request"
        or event["scope"] != "candidate"
        or not re.fullmatch(r"[1-9][0-9]*", event["pr"])
        or type(event["version"]) is not int
        or event["version"] not in (1, 2, selection.VERSION)
        or event["policy"] != ("compare" if event["version"] == 1 else selection.POLICY)
        or (event["version"] != 1 and builder.get("full") != full)
        or event["head"] != event["pr_head"]
        or event["head"] != selection.git("rev-parse", "HEAD")
        or event["tree"] != selection.git("rev-parse", "HEAD^{tree}")
        or not selection.SHA.fullmatch(event["base"])
        or event["merge_base"]
        != selection.git("merge-base", event["base"], event["head"])
        or not all(
            (event["pipeline"], event["workflow"], builder["builder"], builder["url"])
        )
        or not re.fullmatch(r"[0-9a-f]{64}", builder["manifest"])
        or builder["requested"] != "full"
        or builder["assignment"] != full
        or not builder["report"]
        or builder["candidate"] != selection.candidate(builder["report"], event, full)
    ):
        raise ValueError("Expected a full comparison on the checked-out PR head")

    # Production edits still run full under test-only filtering. A filtered
    # request cannot serve as a control, even if it selected every bundle.
    if event["version"] == selection.VERSION and builder["violation"] is not False:
        raise ValueError("Unsafe ownership comparison")
    if event["version"] >= 2:
        requested, _ = selection.requested_scope(
            event, builder["report"], builder["candidate"], full
        )
        if requested != "full":
            raise ValueError("Expected a full comparison under the checked-out policy")

    # Legacy comparison runs always assigned the full suite. Only this
    # diagnostic accepts their records without a separate full inventory.
    counts, failures = worker_coverage(
        {**builder, "full": full}, selection.digest(path), workers
    )

    # Native filtering never removes GitHub checks. Any failed independent
    # job invalidates this sample even when all proposed native tests passed.
    url = actions(event, builder["report"]["tla_specs"], run, jobs, checkout)
    if not url:
        failures["github"] = {
            job["name"]: [
                s["name"] for s in job.get("steps", []) if s["conclusion"] == "failure"
            ]
            for job in jobs["jobs"]
            if job["conclusion"] not in ("success", "skipped")
        } or "Missing, stale or inconsistent GitHub evidence"
    return {
        "event": event,
        "builder": builder["url"],
        "github": url or run.get("html_url"),
        "github_checkout": checkout,
        "coverage": counts,
        "failures": failures,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--github-checkout", help="Merge SHA from this attempt's checkout log"
    )
    parser.add_argument("selection", type=Path)
    parser.add_argument("run", type=Path, help="GitHub Actions CI run JSON")
    parser.add_argument(
        "jobs", type=Path, help="Jobs JSON for this attempt (per_page=100)"
    )
    parser.add_argument(
        "workers", type=Path, nargs="+", help="Worker comparison.json files"
    )
    args = parser.parse_args()
    try:
        summary = summarize(
            args.selection,
            json.loads(args.run.read_text()),
            json.loads(args.jobs.read_text()),
            [selection.read_record(path) for path in args.workers],
            args.github_checkout,
        )
    except (
        KeyError,
        OSError,
        TypeError,
        ValueError,
        AttributeError,
        subprocess.SubprocessError,
    ) as error:
        parser.error(f"Incomplete comparison: {error}")
    print(json.dumps(summary, sort_keys=True, indent=2))
    return int(bool(summary["failures"]))


if __name__ == "__main__":
    sys.exit(main())
