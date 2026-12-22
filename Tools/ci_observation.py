"""Expand GitHub wrappers and check their child results in the same attempt."""

from collections import Counter, defaultdict
import json
import os
from pathlib import Path
import subprocess
import sys
import unittest

from Tools.ci_suites import playwright_projects, workspaces
from Tools.repository import repository_root


FLYOVER = ("flyover:command", "flyover:load-atlas", "npm:stuff-flyover-site:test:unit")
HOST = (*FLYOVER, "attribution:generator", "backup:upgrader", "PeriscopeMacrosTests")
ARCHITECTURE = ("architecture:config", "architecture:rules", "architecture:lint")
PUBLICATION = (
    "python:Tools.Tests.test_installer_update_site.InstallerUpdateSiteTests.test_published_catalog_command_builds_an_empty_site_before_first_publication",
    "python:Tools.Tests.test_installer_update_site.InstallerUpdateSiteTests.test_editor_uses_the_feed_directory_on_a_custom_domain",
)

# A single command is already observed by Actions. Wrappers below additionally
# require each invocation from the runner, including repeated workspace checks.
DIRECT = {
    "Agent guidance check": "guidance",
    "ShellCheck": "shellcheck",
    "Test lint rules": "npm:stuff-web-tooling:test:lint",
    "SwiftFormat": "swiftformat",
    "SF Symbol lint": "sf-symbols",
    "String Catalog lint": "xcstrings",
    "Attribution report check": "attribution",
    "Test Mr Review on the Mac": "MrReviewHostTests",
    "Build the shared Mr Review app for Mac Catalyst": "MrReviewCatalyst",
}


def catalog():
    path = repository_root(__file__) / "Tools/ci-validation-jobs.json"
    return json.loads(path.read_text())["github_actions"]


def by_step(root, flags):
    packages = workspaces(root) if (root / "package.json").exists() else {}
    projects = playwright_projects(root) if packages else {}

    def workspace_scripts(script):
        return [
            f"npm:{name}:{script}"
            for name, package in packages.items()
            if script in package.get("scripts", {})
        ]

    def browsers(name):
        return [
            f"npm:{name}:test:browser:{project}" for project in projects.get(name, ())
        ]

    children = {
        **{step: [suite] for step, suite in DIRECT.items()},
        "Python, TypeScript, and CSS lint": [
            f"npm:stuff-web-tooling:{script}"
            for script in ("lint:python", "lint:web", "lint:css", "format:python:check")
        ],
        "Retained tool tests": ["python:Tools/Tests", *PUBLICATION, "ruby:Tools/Tests"],
        "CircleCI helper tests and snapshot plan": [
            "python:.circleci/Tests",
            "snapshot-shards:check",
        ],
        "RegionKit boundary converter tests": ["python:Where/RegionKit/Tools"],
        "Subway Mosaic checks and unit tests": [
            "mosaic:eslint",
            "mosaic:stylelint",
            "npm:stuff-subway-mosaic:check",
            "npm:stuff-subway-mosaic:test:unit",
        ],
        "Subway Mosaic publication checks": list(PUBLICATION),
        "Astro and TypeScript checks": workspace_scripts("check"),
        "Web unit tests": workspace_scripts("test:unit"),
        "Flyover command regressions": list(FLYOVER),
        "Flyover browser regressions": browsers("stuff-flyover-site"),
        "Subway Mosaic browser regressions": browsers("stuff-subway-mosaic"),
        "Validate and enforce architecture": list(ARCHITECTURE),
        "Enforce architecture": [ARCHITECTURE[0], ARCHITECTURE[-1]],
        "Host-side regression tests": list(HOST),
        "Verify the unsigned installer handoff": [
            "installer:deployed",
            "installer:proposed",
        ],
    }
    enabled = dict(flags)
    enabled.setdefault(
        "run_flyover_command", str(flags.get("selection") == "web").lower()
    )
    enabled.setdefault(
        "run_review_architecture", str(flags.get("selection") == "review").lower()
    )
    steps = catalog()["steps"]
    return {
        step: suites
        for step, suites in children.items()
        if enabled.get(steps[step]["flag"]) == "true"
    }


def expected(root, flags, *, nested_only=False):
    result = defaultdict(list)
    steps = catalog()["steps"]
    for name, suites in by_step(root, flags).items():
        if not nested_only or name not in DIRECT:
            result[steps[name]["job"]].extend(suites)
    return dict(result)


def identity(env):
    return {
        key: env[key]
        for key in (
            "GITHUB_REPOSITORY",
            "GITHUB_SHA",
            "GITHUB_RUN_ID",
            "GITHUB_RUN_ATTEMPT",
            "GITHUB_JOB",
        )
    }


def results_path(env):
    return Path(env["RUNNER_TEMP"]) / "suite-results.jsonl"


def record(suite, status, env):
    row = {"attempt": identity(env), "suite": suite, "status": status}
    with results_path(env).open("a") as stream:
        print(json.dumps(row), file=stream)


def verify(assigned, results, attempt):
    observed = Counter()
    failures = []
    for row in results:
        suite = row["suite"]
        if row["attempt"] != attempt:
            failures.append(f"stale result for {suite}")
            continue
        observed[suite] += 1
        if row["status"] != "success":
            failures.append(f"{row['status']}: {suite}")
    missing = Counter(assigned) - observed
    failures.extend(f"unverified: {suite}" for suite in missing.elements())
    for suite, count in sorted(observed.items()):
        print(f"{count} invocation(s) of {suite}")
    for failure in failures:
        print(failure, file=sys.stderr)
    return int(bool(failures))


def verify_job(root, env, *, models=None):
    checkout = subprocess.check_output(
        ["git", "rev-parse", "HEAD"], cwd=root, text=True
    ).strip()
    if checkout != env["GITHUB_SHA"]:
        raise ValueError("Suite checkout differs from the event")
    if models:
        assigned = [f"tla:{spec}" for spec in models]
    else:
        changes = json.loads(env["CI_SELECTION"])
        flags = changes["outputs"]
        if changes["result"] != "success" or flags.get("verified") != "success":
            # Keep all fallback workers, even if the failed classifier emitted false.
            from Tools.ci_changes import full

            flags = full("").outputs() | {
                "run_flyover_command": str(
                    flags.get("run_host_tests") == "false"
                ).lower()
            }
        name = catalog()["job_names"][env["GITHUB_JOB"]]
        assigned = expected(root, flags, nested_only=True).get(name, [])
    path = results_path(env)
    results = (
        [json.loads(line) for line in path.read_text().splitlines()]
        if path.exists()
        else []
    )
    return verify(assigned, results, identity(env))


def run_tests(args, env):
    """unittest discovery shortens a case's module name. Restore the same ID as a named run."""

    class Results(unittest.TextTestResult):
        def startTest(self, test):
            super().startTest(test)
            self.status = "failure"

        def addSuccess(self, test):
            super().addSuccess(test)
            self.status = "success"

        def addSkip(self, test, reason):
            super().addSkip(test, reason)
            self.status = "skipped"

        def stopTest(self, test):
            super().stopTest(test)
            name = test.id().removeprefix("Tools.Tests.")
            suite = f"python:Tools.Tests.{name}"
            if suite in PUBLICATION:
                record(suite, self.status, env)

    program = unittest.main(
        module=None,
        argv=["unittest", *args],
        exit=False,
        testRunner=unittest.TextTestRunner(resultclass=Results),
    )
    result = program.result
    status = int(not result.wasSuccessful() or result.testsRun == len(result.skipped))
    if args[0] == "discover":
        root = args[args.index("-s") + 1]
        record(f"python:{root}", "failure" if status else "success", env)
    return status


def browser_results(report):
    """A listed project with no completed test is not evidence of execution."""
    projects = defaultdict(list)

    def visit(suite):
        for spec in suite.get("specs", []):
            for test in spec["tests"]:
                projects[test["projectName"]].extend(
                    item["status"] for item in test["results"]
                )
        for child in suite.get("suites", []):
            visit(child)

    visit(report)
    return {
        name: "success"
        if "passed" in results and set(results) <= {"passed", "skipped"}
        else "failure"
        for name, results in projects.items()
    }


def main(args, env):
    mode, *args = args
    if mode == "verify":
        return verify_job(repository_root(__file__), env)
    if mode == "models":
        return verify_job(repository_root(__file__), env, models=args)
    if mode == "unittest":
        return run_tests(args, env)
    if mode == "browser":
        report = json.loads(Path(env["PLAYWRIGHT_JSON_OUTPUT_FILE"]).read_text())
        for project, result in browser_results(report).items():
            record(f"npm:{args[0]}:test:browser:{project}", result, env)
        return 0
    if mode == "run":
        status = subprocess.run(args[1:]).returncode
    elif mode == "result":
        status = int(args[1])
    else:
        raise ValueError("Unknown suite observation")
    record(args[0], "failure" if status else "success", env)
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:], os.environ))
