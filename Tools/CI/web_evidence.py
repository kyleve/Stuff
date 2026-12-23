"""Check immutable evidence for one CircleCI web attempt.

The caller pins a fresh setup from the provider trigger, checks the PR parents
and recomputes its own assignment. A matching head or a green job alone cannot
supply that expectation. These checks do not fetch credentials or dispatch CI.
"""

from collections import defaultdict
from dataclasses import dataclass
import re
import subprocess

from Tools.circleci_pipeline import uuid


WORKFLOW = "Web CI"
JOB = "Web Checks & Tests"
SHA = r"[0-9a-f]{40}"
NUMBER = r"[1-9][0-9]*"
PACKAGE = r"(?:@[a-z0-9_.-]+/)?[a-z0-9][a-z0-9_.-]*"
FIELDS = {
    "version",
    "provider",
    "environment",
    "repository",
    "event",
    "pr",
    "base",
    "revision",
    "tree",
    "config",
    "policy",
    "pipeline_id",
    "setup_job_id",
    "sites",
    "inventory",
    "expected",
}


def _require(condition, detail):
    if not condition:
        raise ValueError(detail)


def _match(pattern, value):
    return isinstance(value, str) and re.fullmatch(pattern, value, re.ASCII)


def _ids(*values):
    _require(
        all(uuid(value) == value for value in values)
        and len(set(values)) == len(values),
        "Expected distinct CircleCI identities",
    )


@dataclass(frozen=True)
class PullMerge:
    """Keep the trigger branch and the exact checkout that passed validation together."""

    base_ref: str
    checkout: str
    tree: str


def _commit(root, checkout):
    _require(_match(SHA, checkout), "Unpinned checkout")
    tree, *parents = subprocess.check_output(
        [
            "git",
            "--no-replace-objects",
            "show",
            "--no-patch",
            "--format=%T %P",
            checkout,
            "--",
        ],
        cwd=root,
        text=True,
        stderr=subprocess.PIPE,
        timeout=10,
    ).split()
    _require(_match(SHA, tree), "Invalid checkout tree")
    return tree, parents


def checkout_tree(root, checkout, revision, base=""):
    """An ordinary PR runs its prospective merge, a push or API gate its source commit."""
    _require(_match(SHA, revision), "Unpinned checkout")
    tree, parents = _commit(root, checkout)
    if base:
        _require(_match(SHA, base) and parents == [base, revision], "Wrong PR parents")
    else:
        _require(checkout == revision, "Wrong source revision")
    return tree


def pull_merge(root, checkout, *, pr, base_ref, base, revision, trunk=None):
    """Follow GitHub's published merge refs back to main, without trusting ancestry alone."""
    if base_ref == "main":
        _require(_match(SHA, base), "Missing PR base")
        return PullMerge(
            base_ref, checkout, checkout_tree(root, checkout, revision, base)
        )
    _require(
        _match(NUMBER, pr) and base_ref and _match(SHA, base) and _match(SHA, revision),
        "Invalid stacked PR",
    )
    # One advertisement binds each merge and head to the same PR. Neither a
    # local merge with plausible parents nor an older, equal tree is evidence.
    output = subprocess.check_output(
        [
            "git",
            "ls-remote",
            "--refs",
            "origin",
            "refs/heads/main",
            f"refs/heads/{base_ref}",
            "refs/pull/*/head",
            "refs/pull/*/merge",
        ],
        cwd=root,
        text=True,
        stderr=subprocess.PIPE,
        timeout=30,
    )
    refs = {ref: sha for sha, ref in (line.split() for line in output.splitlines())}
    main = refs.get("refs/heads/main")
    _require(
        _match(SHA, main)
        and (trunk is None or trunk == main)
        and refs.get(f"refs/heads/{base_ref}") == base
        and refs.get(f"refs/pull/{pr}/head") == revision
        and refs.get(f"refs/pull/{pr}/merge") == checkout,
        "Stack moved since the event",
    )
    tree, parents = _commit(root, checkout)
    _require(len(parents) == 2 and parents[1] == revision, "Wrong stack head")
    lower = parents[0]
    merges = {
        sha: refs.get(ref.removesuffix("merge") + "head")
        for ref, sha in refs.items()
        if ref.startswith("refs/pull/") and ref.endswith("/merge")
    }
    _require(lower != main and merges.get(lower) == base, "Wrong lower PR")
    while lower != main:
        _, parents = _commit(root, lower)
        _require(
            len(parents) == 2 and parents[1] == merges.pop(lower, None),
            "Unverified stack parent",
        )
        lower = parents[0]
    return PullMerge(base_ref, checkout, tree)


def _suite_site(suite):
    match = re.fullmatch(
        rf"npm:({PACKAGE}):(?:check|test:unit|test:browser:[\w-]+)", suite, re.ASCII
    )
    if match:
        return match[1]
    from Tools.CI.ci_observation import FLYOVER, PUBLICATION

    if suite in FLYOVER:
        return "stuff-flyover-site"
    if suite in (*PUBLICATION, "mosaic:eslint", "mosaic:stylelint"):
        return "stuff-subway-mosaic"
    raise ValueError("Unknown web suite")


def validate_assignment(record):
    """Validate shape and internal consistency, independently of the full catalog."""
    _require(
        isinstance(record, dict)
        and (
            record.keys() == FIELDS
            or (
                record.keys() == FIELDS | {"stack_merge"}
                and record["event"] == "pull_request"
                and _match(SHA, record["stack_merge"])
            )
        ),
        "Incomplete web assignment",
    )
    _require(
        type(record["version"]) is int
        and record["version"] == 1
        and record["provider"] == "circleci"
        and record["environment"] == "macOS"
        and _match(r"[\w.-]+/[\w.-]+", record["repository"])
        and _match(r"[\w.-]+", record["policy"])
        and _match(SHA, record["tree"])
        and _match(SHA, record["revision"])
        and record["config"] == record["revision"],
        "Invalid web identity",
    )
    _ids(record["pipeline_id"], record["setup_job_id"])
    event = record["event"]
    if event == "pull_request":
        _require(
            _match(NUMBER, record["pr"]) and _match(SHA, record["base"]),
            "Invalid PR identity",
        )
    else:
        _require(
            event in ("push", "api")
            and record["pr"] == ""
            and (
                record["base"] == "" or event == "push" and _match(SHA, record["base"])
            ),
            "Invalid main or manual identity",
        )
    for key in ("inventory", "sites", "expected"):
        values = record[key]
        _require(
            isinstance(values, list)
            and all(isinstance(value, str) and value for value in values)
            and values == sorted(set(values)),
            f"Invalid web {key}",
        )
    inventory = {suite: _suite_site(suite) for suite in record["inventory"]}
    selected = set(record["sites"])
    _require(
        inventory
        and selected <= set(inventory.values())
        and record["expected"]
        == [suite for suite, site in inventory.items() if site in selected]
        and (event != "api" or record["expected"] == record["inventory"]),
        "Incomplete web selection",
    )


def assignment(preview, *, merge=None, **identity):
    record = {
        **identity,
        "provider": "circleci",
        "environment": "macOS",
        "version": preview["version"],
        "sites": preview["sites"],
        "inventory": preview["inventory"],
        "expected": preview["assigned"],
    }
    # Direct-to-main evidence is also read after landing, when the temporary
    # merge commit may have disappeared. Only a stack adds another parent identity.
    if merge and merge.base_ref != "main":
        record["stack_merge"] = merge.checkout
    validate_assignment(record)
    rows = preview["proposed"]
    _require(
        all(
            row["provider"] == "circleci"
            and row["environment"] == "macOS"
            and row["job"] == JOB
            and row["step"] == _suite_site(row["suite"])
            for row in rows
        )
        and sorted(row["suite"] for row in rows) == record["expected"],
        "Missing, repeated or ineligible web assignment",
    )
    return record


def worker_identity(setup, workflow_id, job_id):
    validate_assignment(setup)
    _require(setup["expected"], "Empty assignment cannot allocate a web worker")
    _ids(setup["pipeline_id"], setup["setup_job_id"], workflow_id, job_id)
    return {
        "CI_REPOSITORY": setup["repository"],
        "CI_CHECKOUT_SHA": setup["revision"],
        "CI_WEB_TREE": setup["tree"],
        "CI_PIPELINE_ID": setup["pipeline_id"],
        "CI_SETUP_JOB_ID": setup["setup_job_id"],
        "CIRCLE_WORKFLOW_ID": workflow_id,
        "CIRCLE_WORKFLOW_JOB_ID": job_id,
    }


def observed_identity(env):
    """The worker reads its own job identity independently of setup's assignment."""
    _require(
        env.get("CIRCLECI") == "true"
        and env.get("GITHUB_ACTIONS") != "true"
        and _match(r"[\w.-]+/[\w.-]+", env.get("CI_REPOSITORY"))
        and _match(SHA, env.get("CI_CHECKOUT_SHA"))
        and _match(SHA, env.get("CI_WEB_TREE")),
        "Missing hosted CircleCI identity",
    )
    ids = (
        "CI_PIPELINE_ID",
        "CI_SETUP_JOB_ID",
        "CIRCLE_WORKFLOW_ID",
        "CIRCLE_WORKFLOW_JOB_ID",
    )
    _ids(*(env.get(key) for key in ids))
    return {
        key: env[key]
        for key in ("CI_REPOSITORY", "CI_CHECKOUT_SHA", "CI_WEB_TREE", *ids)
    }


def worker_record(setup, workflow_id, job_id, results):
    identity = worker_identity(setup, workflow_id, job_id)
    actual = []
    for row in results:
        _require(
            isinstance(row, dict)
            and row.get("attempt") == identity
            and row.get("status") == "success"
            and isinstance(row.get("suite"), str),
            "Stale or failed web result",
        )
        actual.append(row["suite"])
    _require(
        sorted(actual) == setup["expected"], "Missing, repeated or unexpected web suite"
    )
    return dict(
        setup,
        workflow_id=workflow_id,
        job_id=job_id,
        executed=sorted(actual),
        verified=True,
    )


def _match_record(actual, expected):
    _require(
        isinstance(actual, dict)
        and actual == expected
        and actual["verified"] is True
        and type(actual["version"]) is int,
        "Stale or incomplete web evidence",
    )


def validate_worker(setup, worker, workflow_id, job_id):
    worker_identity(setup, workflow_id, job_id)
    _match_record(
        worker,
        dict(
            setup,
            workflow_id=workflow_id,
            job_id=job_id,
            executed=setup["expected"],
            verified=True,
        ),
    )


def _verification(setup, run, attempt, workflow_id, job_id):
    _require(_match(NUMBER, run) and _match(NUMBER, attempt), "Missing GitHub attempt")
    if setup["expected"]:
        worker_identity(setup, workflow_id, job_id)
    else:
        validate_assignment(setup)
        _require(workflow_id == job_id == "", "Worker for empty assignment")
    return dict(
        setup,
        run=run,
        attempt=attempt,
        workflow_id=workflow_id,
        job_id=job_id,
        verified=True,
    )


def validate_verification(setup, verification, run, attempt, workflow_id, job_id):
    _match_record(verification, _verification(setup, run, attempt, workflow_id, job_id))


def provider_items(page):
    _require(
        isinstance(page, dict)
        and page.get("next_page_token") is None
        and isinstance(page.get("items"), list)
        and all(isinstance(item, dict) for item in page["items"]),
        "Incomplete CircleCI page",
    )
    return page["items"]


class Pending(ValueError):
    """An incomplete provider page can still arrive within the polling budget."""


def fresh_setup(statuses, since, *, includes=None):
    """Pin the unique setup started in this event window, including failed retries."""
    from Tools.CI.ci_native_evidence import CIRCLECI_BOT_ID, JOB_URL, status_second

    _require(
        isinstance(statuses, list) and len(statuses) < 100, "Truncated status history"
    )
    started = set()
    for status in statuses:
        if status["context"] != "ci/circleci: select-workflows":
            continue
        if status_second(status["created_at"]) < status_second(since):
            continue
        match = JOB_URL.fullmatch(status.get("target_url") or "")
        _require(
            match and (status.get("creator") or {}).get("id") == CIRCLECI_BOT_ID,
            "Untrusted setup",
        )
        workflow = match[1].split("/")[-1]
        if includes is not None and not includes(workflow):
            continue
        _require(status["state"] in ("pending", "success"), "Failed setup")
        started.add((workflow, match[2], status["state"]))
    if not started or (len(started) == 1 and next(iter(started))[2] == "pending"):
        raise Pending("Waiting for the CircleCI setup status")
    _require(
        len(started) == 2
        and {row[2] for row in started} == {"pending", "success"}
        and len({row[:2] for row in started}) == 1,
        "No unique fresh setup",
    )
    return next(iter(started))[:2]


def verify_attempt(
    expected, setup, *, workflows, setup_jobs, jobs, worker, run, attempt
):
    """Check an entire pipeline, including all retries, against the pinned expectation.

    The setup artifact is required even if both sides predict no worker. The
    native verifier runs independently, so its workflow may still be running.
    """
    validate_assignment(expected)
    validate_assignment(setup)
    _require(expected == setup, "Setup disagrees with independent selection")
    items = provider_items(workflows)
    _require(
        all(item.get("pipeline_id") == expected["pipeline_id"] for item in items),
        "Mixed pipelines",
    )
    initial = [w for w in items if w.get("tag") == "setup"]
    web = [w for w in items if w.get("name") == WORKFLOW]
    _require(
        len(initial) == 1 and initial[0].get("status") == "success",
        "Failed or ambiguous setup",
    )
    selectors = provider_items(setup_jobs)
    _require(
        len(selectors) == 1
        and selectors[0].get("name") == "select-workflows"
        and selectors[0].get("id") == expected["setup_job_id"]
        and selectors[0].get("status") == "success",
        "Wrong setup job",
    )
    _ids(
        expected["pipeline_id"],
        expected["setup_job_id"],
        *(row.get("id") for row in items),
    )
    if not expected["expected"]:
        _require(
            not web and jobs is None and worker is None, "Unexpected web execution"
        )
        return _verification(expected, run, attempt, "", "")

    _require(
        len(web) == 1 and web[0].get("status") == "success",
        "Failed or ambiguous web workflow",
    )
    workers = provider_items(jobs)
    _require(
        len(workers) == 1
        and workers[0].get("name") == JOB
        and workers[0].get("status") == "success",
        "Expected one successful web worker",
    )
    workflow_id, job_id = web[0]["id"], workers[0].get("id")
    validate_worker(expected, worker, workflow_id, job_id)
    return _verification(expected, run, attempt, workflow_id, job_id)


def browser_cases(report, *, expected=None):
    """Keep project and test ID together for a matched full/focused comparison."""
    cases = defaultdict(dict)

    def visit(group):
        for spec in group.get("specs", []):
            for test in spec["tests"]:
                name, case = test["projectName"], spec["id"]
                results = test["results"]
                _require(
                    isinstance(name, str)
                    and name
                    and isinstance(case, str)
                    and case
                    and case not in cases[name]
                    and len(results) == 1
                    and results[0].get("retry", 0) == 0
                    and results[0]["status"] in ("passed", "skipped"),
                    "Repeated, failed or unverified Playwright case",
                )
                cases[name][case] = results[0]["status"]
        for child in group.get("suites", []):
            visit(child)

    _require(not report.get("errors"), "Playwright run failed")
    visit(report)
    _require(
        cases and all("passed" in values.values() for values in cases.values()),
        "Missing or all-skipped Playwright project",
    )
    _require(
        expected is None or cases == expected, "Different Playwright case IDs or skips"
    )
    return dict(cases)
