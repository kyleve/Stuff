"""Verify a single GitHub Actions attempt and the checks that actually ran."""

import re

from Tools.CI.Sources.ci_native_evidence import UUID


def succeeded(record):
    return record["status"] == "completed" and record["conclusion"] == "success"


def completed_step(steps, name, *, required=True, prefix=None):
    matches = [
        step
        for step in steps
        if (step["name"].startswith(prefix) if prefix else step["name"] == name)
    ]
    if len(matches) != 1 or matches[0]["status"] != "completed":
        return False
    if not required:
        return matches[0]["conclusion"] == "skipped"
    return matches[0]["name"] == name and succeeded(matches[0])


def step_flags(outputs, *, unchanged_night=False):
    """Share derived conditions between the runner and completed attempt checks."""
    return {
        **outputs,
        # The Linux verifier also checks explicitly empty CircleCI assignments.
        "run_web": str(not unchanged_night).lower(),
        "run_review_architecture": str(outputs["selection"] == "review").lower(),
    }


def verified_pipeline(job):
    prefix = "Verified web pipeline "
    markers = [step for step in job["steps"] if step["name"].startswith(prefix)]
    if len(markers) == 1 and succeeded(markers[0]):
        pipeline = markers[0]["name"].removeprefix(prefix)
        if re.fullmatch(UUID, pipeline):
            return pipeline
    return None


def matches_workers(by_name, jobs_config, decision, *, unchanged_night=False):
    if unchanged_night and decision.selection != "reused":
        return False
    flags = step_flags(decision.outputs(), unchanged_night=unchanged_night)
    # Linux cannot evaluate SwiftPM. Require a positive result from this
    # attempt's Mac comparison before accepting two skipped reader steps.
    marker = "Verified unaffected Mr Review inputs"
    mac = by_name[jobs_config["job_names"]["test-macos"]]
    proofs = [s for s in mac.get("steps", []) if s["name"] == marker]
    skipped = bool(proofs) and completed_step(proofs, marker)
    if proofs and not (
        completed_step(proofs, marker, required=False)
        or (skipped and decision.selection == "native" and decision.review_available)
    ):
        return False
    flags["run_review_tests"] = str(decision.review_available and not skipped).lower()
    for name, flag in jobs_config["workers"].items():
        expected = "success" if flags[flag] == "true" else "skipped"
        if by_name[name]["conclusion"] != expected or (
            expected == "skipped" and by_name[name].get("steps")
        ):
            return False
    for name, step in jobs_config["steps"].items():
        job = by_name[step["job"]]
        required = flags[step["flag"]] == "true"
        if job["conclusion"] == "skipped":
            if required:
                return False
        elif not completed_step(job["steps"], name, required=required):
            return False
    jobs = jobs_config["job_names"]
    if flags["run_tools"] == "true" and not completed_step(
        by_name[jobs["test-tools"]]["steps"],
        "Verified tool groups " + decision.tool_groups,
        prefix="Verified tool groups ",
    ):
        return False
    return unchanged_night or bool(verified_pipeline(by_name[jobs["test-web"]]))


def attempt_jobs(get, run, jobs_config):
    """Do not fill holes in a partial rerun with jobs from an earlier attempt."""
    run_id = run["id"]
    attempt = run["run_attempt"]
    if not all(type(value) is int and value > 0 for value in (run_id, attempt)):
        return None
    response = get(f"actions/runs/{run_id}/attempts/{attempt}/jobs?per_page=100")
    jobs = response["jobs"]
    classifier = jobs_config["classifier"]
    required = {
        classifier,
        *jobs_config["workers"],
        *jobs_config["nightly_jobs"].values(),
    }
    if response["total_count"] != len(jobs) or len(jobs) != len(required):
        return None
    by_name = {job["name"]: job for job in jobs}
    if by_name.keys() != required or not all(
        job["status"] == "completed"
        and job["run_id"] == run_id
        and job["run_attempt"] == attempt
        and job["head_sha"] == run["head_sha"]
        for job in jobs
    ):
        return None

    return by_name


def attempt_url(run):
    return f"https://github.com/{run['repository']['full_name']}/actions/runs/{run['id']}/attempts/{run['run_attempt']}"


def skipped_nightly_jobs(by_name, jobs_config):
    return all(
        by_name[name]["conclusion"] == "skipped" and not by_name[name].get("steps")
        for name in jobs_config["nightly_jobs"].values()
    )


def matches_validation(by_name, jobs_config, decision, *, unchanged_night=False):
    if decision.violation:
        return False
    classifier = by_name[jobs_config["classifier"]]
    if not succeeded(classifier) or not matches_workers(
        by_name, jobs_config, decision, unchanged_night=unchanged_night
    ):
        return False
    steps = classifier["steps"]
    selection = jobs_config["selection_step"]
    prefix = jobs_config["tla_check_step"]
    return completed_step(
        steps, f"{selection} {decision.selection}", prefix=selection
    ) and completed_step(
        steps,
        f"{prefix} {' '.join(decision.tla_specs)}",
        required=bool(decision.tla_specs),
        prefix=prefix,
    )


def validated_actions_run(
    get, pr_number, head_sha, tree_sha, jobs_config, *, base_sha, decision
):
    """Match one complete attempt to the exact worker set for its declared scope."""
    if not decision.can_reuse and decision.selection != "documentation":
        return None
    attempt = verified_pr_attempt(
        get, pr_number, head_sha, tree_sha, jobs_config, base_sha=base_sha
    )
    if not attempt:
        return None
    return attempt if matches_validation(attempt[1], jobs_config, decision) else None


def verified_pr_attempt(get, pr_number, head_sha, tree_sha, jobs_config, *, base_sha):
    """Identify the latest attempt. Callers must check its selection and workers."""
    runs = get(
        "actions/workflows/ci.yml/runs"
        f"?event=pull_request&head_sha={head_sha}&per_page=1"
    )["workflow_runs"]
    if len(runs) != 1:
        return None
    run = runs[0]
    if (
        not succeeded(run)
        or run["event"] != "pull_request"
        or run["path"] != ".github/workflows/ci.yml"
        or run["head_sha"] != head_sha
        or run["head_repository"]["id"] != run["repository"]["id"]
    ):
        return None

    # A historical run's associated PR points to today's head. Its immutable
    # run and job SHAs, plus the PR/tree marker, identify the actual checkout.
    # GitHub can drop the association after merge or branch deletion.
    if run["pull_requests"] and not any(
        pr["number"] == pr_number for pr in run["pull_requests"]
    ):
        return None

    by_name = attempt_jobs(get, run, jobs_config)
    if not by_name or not skipped_nightly_jobs(by_name, jobs_config):
        return None
    steps = by_name[jobs_config["classifier"]]["steps"]
    markers = {
        "Check agent guidance for PR ": f"Check agent guidance for PR #{pr_number} on tree {tree_sha}",
        "PR base ": f"PR base {base_sha}",
    }
    if not all(
        completed_step(steps, name, prefix=prefix) for prefix, name in markers.items()
    ):
        return None
    return attempt_url(run), by_name
