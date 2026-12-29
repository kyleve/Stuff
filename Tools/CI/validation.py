"""Match this workflow's completed checks with CircleCI's actual job IDs."""

import json
from urllib.parse import urlencode
from urllib.request import urlopen

from Tools.circleci_pipeline import uuid
from Tools.CI.ios_scope import roles as native_roles


# Unit and snapshot workers already stamp their JUnit files with job IDs.
# The other jobs share small completion records alongside the native build.
CHECKS = {
    "lint-mac": {"lint-mac"},
    "lint-web": {"lint-web", "lint-rules"},
    "architecture": {"architecture"},
    "models": {"models"},
    "test-tools": {"test-tools", "fastlane"},
    "test-macos": {"test-macos", "deployed-controller", "proposed-controller"},
    "build-ios-tests": {"build-ios-tests"},
    "test-web": {"test-web"},
}
VERIFIER = "verify-validation"


def expected_jobs(layout):
    return (
        (CHECKS.keys() - {"build-ios-tests"}) | native_roles(layout).keys() | {VERIFIER}
    )


JOBS = expected_jobs("sharded")
GUARDS = {
    "Tools.CI.Tests.test_ci_workflows.CIWorkflowTests." + method
    for method in (
        "test_full_validation",
        "test_circleci_event_matrix",
        "test_conditional_host_checks",
        "test_both_controllers_check_the_same_generated_source_without_fallback",
        "test_native_jobs_cover_both_schemes_and_all_workers",
        "test_checkout_accepts_only_the_expected_merge_or_exact_push",
        "test_upper_lint_rejects_moved_merges_and_old_attempts",
    )
}


def read(url):
    # This repository is public. Validation has no API credentials.
    with urlopen(url, timeout=15) as response:
        return json.load(response)


def jobs(workflow, fetch=read):
    """Follow the public job list. The caller bounds the whole verification."""
    url = f"https://circleci.com/api/v2/workflow/{uuid(workflow)}/job"
    page = fetch(url)
    seen = set()
    while True:
        yield from page["items"]
        token = page.get("next_page_token")
        if token is None:
            return
        if not isinstance(token, str) or not token or token in seen:
            raise ValueError("Invalid or repeated CircleCI job page token")
        seen.add(token)
        page = fetch(f"{url}?{urlencode({'page-token': token})}")


def job_ids(items, verifier, event, layout="sharded"):
    # GitHub receives per-job statuses as well as the workflow check.
    # A manual run on a PR head needs its own set of status names.
    required = expected_jobs(layout)
    roles = {f"{name} ({event})": name for name in required}
    ids = {}
    for item in items:
        label = item["name"]
        name = roles.get(label)
        job = uuid(item["id"])
        if name is None or name in ids or job in ids.values():
            raise ValueError(f"Unexpected or duplicate CircleCI job {label} ({job})")
        if name == VERIFIER:
            if job != verifier or item["status"] != "running":
                raise ValueError(f"Expected the current running verifier {verifier}")
        elif item["status"] != "success":
            raise ValueError(f"Expected success for {name}, found {item['status']}")
        ids[name] = job
    if required - ids.keys():
        raise ValueError(f"Missing CircleCI jobs: {sorted(required - ids.keys())}")
    return ids


def verify(directory, items, native, *, workflow, verifier, commit, config, event):
    ids = job_ids(items, verifier, event)
    if native != {"units": ids["test-ios"], "snapshots": ids["snapshot"]}:
        raise ValueError("Native reports do not belong to this workflow's jobs")

    # A successful tools job alone could still have omitted the workflow tests.
    report = directory / f"{ids['test-tools']}.json"
    expected = {check for checks in CHECKS.values() for check in checks} | {report.name}
    actual = {path.name for path in directory.iterdir()}
    if actual != expected:
        raise ValueError(
            f"Missing or unexpected validation evidence: {sorted(actual ^ expected)}"
        )
    for name, checks in CHECKS.items():
        for check in checks:
            path = directory / check
            if path.is_symlink() or path.read_text().split() != [
                workflow,
                ids[name],
                commit,
                config,
            ]:
                raise ValueError(f"Wrong attempt or revision for {check}")
    if report.is_symlink() or not report.is_file():
        raise ValueError("Expected the current tools job's test report")
    passed = json.loads(report.read_text())
    if not isinstance(passed, list) or not GUARDS.issubset(passed):
        raise ValueError(
            "A required configuration check did not pass in this tools job"
        )
    print(
        f"Verified {len(ids) - 1} jobs for {workflow} at {commit} with config {config}"
    )
