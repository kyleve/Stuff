"""Identify the successful CI checks on the landed PR's exact source tree."""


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


def matches_workers(by_name, jobs_config, decision):
    flags = decision.outputs()
    flags["run_review_tests"] = str(decision.review_available).lower()
    flags["run_review_architecture"] = str(decision.selection == "review").lower()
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
    return True


def validated_actions_run(
    get, pr_number, head_sha, tree_sha, jobs_config, *, base_sha, decision
):
    """Match one complete attempt to the exact worker set for its declared scope."""
    if not decision.can_reuse and decision.selection != "documentation":
        return None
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

    run_id = run["id"]
    attempt = run["run_attempt"]
    response = get(f"actions/runs/{run_id}/attempts/{attempt}/jobs?per_page=100")
    jobs = response["jobs"]
    classifier = jobs_config["classifier"]
    required = {classifier, *jobs_config["workers"]}
    if response["total_count"] != len(jobs) or len(jobs) != len(required):
        return None
    by_name = {job["name"]: job for job in jobs}
    if by_name.keys() != required or not all(
        job["status"] == "completed"
        and job["run_id"] == run_id
        and job["run_attempt"] == attempt
        and job["head_sha"] == head_sha
        for job in jobs
    ):
        return None

    if not succeeded(by_name[classifier]) or not matches_workers(
        by_name, jobs_config, decision
    ):
        return None
    steps = by_name[classifier]["steps"]
    selection = jobs_config["selection_step"]
    markers = {
        "Check agent guidance for PR ": f"Check agent guidance for PR #{pr_number} on tree {tree_sha}",
        "PR base ": f"PR base {base_sha}",
        selection: f"{selection} {decision.selection}",
    }
    if not all(
        completed_step(steps, name, prefix=prefix) for prefix, name in markers.items()
    ):
        return None
    prefix = jobs_config["tla_check_step"]
    if not completed_step(
        steps,
        f"{prefix} {' '.join(decision.tla_specs)}",
        required=bool(decision.tla_specs),
        prefix=prefix,
    ):
        return None
    return f"https://github.com/{run['repository']['full_name']}/actions/runs/{run_id}/attempts/{attempt}"
