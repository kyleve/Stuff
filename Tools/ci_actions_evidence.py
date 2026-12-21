"""Identify the successful CI checks on the landed PR's exact source tree."""

from dataclasses import dataclass

from Tools.ci_paths import TLA_SPEC_NAME


@dataclass(frozen=True)
class ActionsRun:
    url: str
    documentation_only: bool
    mr_review_only: bool = False
    subway_mosaic_only: bool = False
    where_core_only: bool = False
    tla_only: bool = False
    checked_tla: tuple[str, ...] = ()


def succeeded(record):
    return record["status"] == "completed" and record["conclusion"] == "success"


def checked_specifications(steps, prefix):
    """Return the exact models checked, or None for ambiguous or failed checks."""
    checks = [step for step in steps if step["name"].startswith(prefix)]
    if not checks:
        return ()
    if len(checks) != 1 or checks[0]["status"] != "completed":
        return None
    check = checks[0]
    if check["conclusion"] == "skipped":
        return ()
    if not succeeded(check) or not check["name"].startswith(prefix + " "):
        return None
    # The classifier supplies sorted, unique names separated by single spaces.
    names = tuple(check["name"].removeprefix(prefix + " ").split(" "))
    if names != tuple(sorted(set(names))) or not all(
        TLA_SPEC_NAME.fullmatch(name) for name in names
    ):
        return None
    return names


def validated_actions_run(
    get, pr_number, head_sha, tree_sha, jobs_config, *, base_sha=None
):
    """Match one complete attempt to the exact worker set for its declared scope."""
    runs = get(
        "actions/workflows/ci.yml/runs"
        f"?event=pull_request&head_sha={head_sha}&per_page=1"
    )["workflow_runs"]
    if not runs:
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
        pr["number"] == pr_number
        and (base_sha is not None or pr["head"]["sha"] == head_sha)
        for pr in run["pull_requests"]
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

    if not succeeded(by_name[classifier]):
        return None
    marker = f"Check agent guidance for PR #{pr_number} on tree {tree_sha}"
    steps = by_name[classifier]["steps"]
    if not any(step["name"] == marker and succeeded(step) for step in steps):
        return None
    if base_sha is not None:
        bases = [step for step in steps if step["name"].startswith("PR base ")]
        if (
            len(bases) != 1
            or bases[0]["name"] != f"PR base {base_sha}"
            or not succeeded(bases[0])
        ):
            return None
    checked_tla = checked_specifications(steps, jobs_config["tla_check_step"])
    if checked_tla is None:
        return None
    selected = None
    for scope in ("mr_review", "subway_mosaic", "where_core", "tla"):
        name = jobs_config[f"{scope}_step"]
        matches = [step for step in steps if step["name"] == name]
        if not matches:
            continue
        if len(matches) != 1 or matches[0]["status"] != "completed":
            return None
        if matches[0]["conclusion"] == "skipped":
            continue
        if not succeeded(matches[0]) or selected is not None:
            return None
        selected = scope

    workers = set(jobs_config["workers"])
    skipped = {name for name in workers if by_name[name]["conclusion"] == "skipped"}
    if not workers or not all(succeeded(by_name[name]) for name in workers - skipped):
        return None
    # A mixed set of successful and skipped workers could also be an interrupted
    # run. Only the classifier can attest that this exact subset was intentional.
    if selected:
        expected = set(jobs_config[f"{selected}_skipped_workers"])
        if skipped != expected or not skipped:
            return None
        if selected == "tla":
            if not checked_tla or skipped != workers:
                return None
        elif skipped == workers:
            return None
    elif skipped and (skipped != workers or checked_tla):
        return None
    url = f"https://github.com/{run['repository']['full_name']}/actions/runs/{run_id}/attempts/{attempt}"
    return ActionsRun(
        url,
        documentation_only=skipped == workers and selected is None,
        mr_review_only=selected == "mr_review",
        subway_mosaic_only=selected == "subway_mosaic",
        where_core_only=selected == "where_core",
        tla_only=selected == "tla",
        checked_tla=checked_tla,
    )
