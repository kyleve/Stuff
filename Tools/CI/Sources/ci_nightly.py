"""Run full validation unless a scheduled attempt proved coverage of this main SHA."""

from dataclasses import replace
import json
import os
import sys
from urllib.error import HTTPError

from Tools.CI.Sources.ci_actions_evidence import (
    attempt_jobs,
    attempt_url,
    completed_step,
    matches_validation,
    skipped_nightly_jobs,
    succeeded,
)
from Tools.CI.Sources.ci_changes import (
    Decision,
    nightly_checkout,
    review_runner,
    write_decision,
)
from Tools.CI.Sources.ci_decision import record_classification
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.CI.Sources.ci_merge_validation import github_reader
from Tools.repository import repository_root


# Bound the work even on a main branch that has been idle for weeks.
HISTORY_LIMIT = 15


def previous_coverage(get, repository, sha, current_run, config, decision):
    history = get(
        "actions/workflows/ci.yml/runs?event=schedule&branch=main"
        f"&head_sha={sha}&per_page={HISTORY_LIMIT}"
    )["workflow_runs"]
    if (
        current_run <= 0
        or len(history) > HISTORY_LIMIT
        or any(
            type(run[key]) is not int or run[key] <= 0
            for run in history
            for key in ("id", "run_number")
        )
        or len({run["id"] for run in history}) != len(history)
        or len({run["run_number"] for run in history}) != len(history)
    ):
        return None
    for run in sorted(history, key=lambda item: item["run_number"], reverse=True):
        if run["id"] == current_run:
            continue
        if (
            not succeeded(run)
            or run["event"] != "schedule"
            or run["path"] != ".github/workflows/ci.yml"
            or run["head_branch"] != "main"
            or run["head_sha"] != sha
            or run["repository"]["full_name"] != repository
            or run["head_repository"]["id"] != run["repository"]["id"]
        ):
            return None

        jobs = attempt_jobs(get, run, config)
        if not jobs or not completed_step(
            jobs[config["classifier"]]["steps"], "Agent guidance check"
        ):
            return None
        # A previous unchanged night can lead back to the actual full run.
        # Any other interruption or incomplete attempt forces a fresh run.
        if skipped_nightly_jobs(jobs, config) and matches_validation(
            jobs, config, Decision("reused", ""), unchanged_night=True
        ):
            continue
        native = jobs[config["nightly_jobs"]["nightly-native"]]
        marker = jobs[config["nightly_jobs"]["nightly-complete"]]
        prefix = config["nightly_complete_step"]
        if (
            matches_validation(jobs, config, decision)
            and succeeded(native)
            and completed_step(native["steps"], config["nightly_native_step"])
            and succeeded(marker)
            and completed_step(marker["steps"], f"{prefix} {sha}", prefix=prefix)
        ):
            return attempt_url(run)
        return None
    return None


def select_nightly(root, env):
    sha = env["GITHUB_SHA"]
    inventory = Inventory(root)
    decision = nightly_checkout(inventory, env)
    decision = replace(decision, review_available=review_runner(inventory, sha))
    # Rerunning a failed schedule keeps its run ID. Excluding that ID from
    # history could otherwise expose an older green run and skip the retry.
    if (
        decision.violation
        or decision.reason_code in {"unavailable_evidence", "checkout_mismatch"}
        or env.get("GITHUB_RUN_ATTEMPT") != "1"
        or not env.get("GH_TOKEN")
    ):
        return decision
    try:
        repository = env["GITHUB_REPOSITORY"]
        config = json.loads((root / "Tools/CI/ci-validation-jobs.json").read_text())
        url = previous_coverage(
            github_reader(repository, env["GH_TOKEN"]),
            repository,
            sha,
            int(env["GITHUB_RUN_ID"]),
            config["github_actions"],
            decision,
        )
    except Exception as error:
        if isinstance(error, HTTPError):
            error.close()
        print(
            f"Cannot verify nightly history ({type(error).__name__}).", file=sys.stderr
        )
        return decision
    if url:
        return Decision(
            "reused", f"Nightly validation already passed for {sha} in {url}."
        )
    return decision


def main():
    try:
        return write_decision(select_nightly(repository_root(__file__), os.environ))
    except Exception as error:
        record_classification(None, os.environ)
        print(
            f"Cannot verify the nightly checkout ({type(error).__name__}).",
            file=sys.stderr,
        )
        return 1


if __name__ == "__main__":
    sys.exit(main())
