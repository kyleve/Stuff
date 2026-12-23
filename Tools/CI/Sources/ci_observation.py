"""Observe hosted child commands and bind results to the current attempt."""

from collections import Counter, defaultdict
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from Tools.CI.Sources.ci_actions_evidence import step_flags
from Tools.CI.Sources.ci_paths import HELPERS, HELPER_DISCOVERY, tool_checks
from Tools.repository import repository_root


FLYOVER = ("flyover:command", "flyover:load-atlas")
HOST = ("attribution:generator", "backup:upgrader", "PeriscopeMacrosTests")
ARCHITECTURE = ("architecture:config", "architecture:rules", "architecture:lint")
PUBLICATION = (
    "python:Tools.InstallerKit.Tests.test_installer_update_site.InstallerUpdateSiteTests.test_published_catalog_command_builds_an_empty_site_before_first_publication",
    "python:Tools.InstallerKit.Tests.test_installer_update_site.InstallerUpdateSiteTests.test_editor_uses_the_feed_directory_on_a_custom_domain",
)

# A single command is already observed by Actions. Wrappers below additionally
# require each assigned child from the runner.
DIRECT = {
    "Agent guidance check": "guidance",
    "ShellCheck": "shellcheck",
    "SwiftFormat": "swiftformat",
    "SF Symbol lint": "sf-symbols",
    "String Catalog lint": "xcstrings",
    "Attribution report check": "attribution",
    "Test Mr Review on the Mac": "MrReviewHostTests",
    "Build the shared Mr Review app for Mac Catalyst": "MrReviewCatalyst",
}


def catalog():
    path = repository_root(__file__) / "Tools/CI/ci-validation-jobs.json"
    return json.loads(path.read_text())["github_actions"]


def _tool_files(root, selection):
    from Tools.Testing.Sources import tool_tests

    # Discover both languages first. An absent language in a known group
    # earns an empty step, while an unknown group must fail the job.
    if selection == ":empty":
        return {}
    groups = [] if not selection or selection == "all" else selection.split(" ")
    if len(groups) != len(set(groups)) or "" in groups or "all" in groups:
        raise ValueError("Invalid tool group list")
    return tool_tests.discover(root, groups)


def _language_files(files, language):
    extension = {"python": ".py", "ruby": ".rb"}[language]
    return {path: group for path, group in files.items() if path.endswith(extension)}


def _group_ids(files, language):
    return [f"{language}:group:{group}" for group in sorted(set(files.values()))]


def by_step(root, flags, *, verify_tools=False):
    selection = flags.get("tool_groups") or "all"
    children = {
        **{step: [suite] for step, suite in DIRECT.items()},
        "Python, TypeScript, and CSS lint": [
            f"npm:stuff-web-tooling:{script}"
            for script in ("lint:python", "lint:web", "lint:css", "format:python:check")
        ],
        "Python and Ruby tool tests": [
            "python:Tools/Tests",
            *PUBLICATION,
            "ruby:Tools/Tests",
        ],
        "Check tool inputs": list(tool_checks(selection, job="test-tools")),
        "Test lint rules": list(tool_checks(selection, job="format")),
        "RegionKit boundary converter tests": ["region:gis"],
        "RegionKit offline reproduction": ["region:offline"],
        "Validate and enforce architecture": list(ARCHITECTURE),
        "Enforce architecture": [ARCHITECTURE[0], ARCHITECTURE[-1]],
        "Host-side regression tests": list(HOST),
        "Verify the unsigned installer handoff": [
            "installer:deployed",
            "installer:proposed",
        ],
    }
    if flags.get("run_tools") == "true" and (verify_tools or selection != "all"):
        # Local full-suite previews keep their aggregate labels. On the
        # runner even a full job needs an execution result for every group.
        files = _tool_files(root, selection)
        children["Python and Ruby tool tests"] = []
        for language in ("python", "ruby"):
            selected = _language_files(files, language)
            suites = _group_ids(selected, language)
            if verify_tools and not suites:
                suites.append(f"{language}:empty")
            # A deleted publication test cannot erase its own obligation.
            if language == "python" and (
                selection == "all" or "InstallerKit" in files.values()
            ):
                suites.extend(PUBLICATION)
            children["Python and Ruby tool tests"].extend(suites)
    enabled = step_flags(flags)
    steps = catalog()["steps"]
    return {
        step: suites
        for step, suites in children.items()
        if enabled.get(steps[step]["flag"]) == "true"
    }


def expected(root, flags, *, nested_only=False, verify_tools=False):
    result = defaultdict(list)
    steps = catalog()["steps"]
    for name, suites in by_step(root, flags, verify_tools=verify_tools).items():
        if not nested_only or name not in DIRECT:
            result[steps[name]["job"]].extend(suites)
    return dict(result)


def identity(env):
    if env.get("CIRCLECI") == "true":
        from Tools.CI.Sources.web_evidence import observed_identity

        if not env.get("CI_WEB_OUTPUT"):
            raise ValueError("Missing CircleCI web output directory")
        return observed_identity(env)
    keys = (
        "GITHUB_REPOSITORY",
        "GITHUB_SHA",
        "GITHUB_RUN_ID",
        "GITHUB_RUN_ATTEMPT",
        "GITHUB_JOB",
    )
    if not all(env.get(key) for key in keys) or not env.get("RUNNER_TEMP"):
        raise ValueError("Missing hosted suite identity or output directory")
    return {key: env[key] for key in keys}


def results_path(env):
    key = "CI_WEB_OUTPUT" if env.get("CIRCLECI") == "true" else "RUNNER_TEMP"
    return Path(env[key]) / "suite-results.jsonl"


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
    expected = Counter(assigned)
    failures.extend(
        f"unverified: {suite}" for suite in (expected - observed).elements()
    )
    failures.extend(f"unexpected invocation: {suite}" for suite in observed - expected)
    for suite, count in sorted(observed.items()):
        print(f"{count} invocation(s) of {suite}")
    for failure in failures:
        print(failure, file=sys.stderr)
    return int(bool(failures))


def _selection(env):
    changes = json.loads(env.get("CI_SELECTION") or "{}")
    flags = changes.get("outputs") or {}
    if changes.get("result") == "success" and flags.get("verified") == "success":
        return flags
    # A failed classifier can have emitted a plausible-looking partial selection.
    from Tools.CI.Sources.ci_changes import full

    return full("").outputs()


def verify_job(root, env, *, models=None):
    checkout = subprocess.check_output(
        ["git", "rev-parse", "HEAD"], cwd=root, text=True
    ).strip()
    if checkout != env["GITHUB_SHA"]:
        raise ValueError("Suite checkout differs from the event")
    if models:
        assigned = [f"tla:{spec}" for spec in models]
    else:
        flags = _selection(env)
        name = catalog()["job_names"][env["GITHUB_JOB"]]
        assigned = expected(
            root,
            flags,
            nested_only=True,
            verify_tools=env["GITHUB_JOB"] == "test-tools",
        ).get(name, [])
    path = results_path(env)
    results = (
        [json.loads(line) for line in path.read_text().splitlines()]
        if path.exists()
        else []
    )
    return verify(assigned, results, identity(env))


def run_tests(args, env, *, tools=False):
    """Use the same fully qualified IDs for named and grouped cases."""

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
            suite = f"python:{test.id()}"
            if suite in PUBLICATION:
                record(suite, self.status, env)

    if tools:
        from Tools.Testing.Sources import tool_tests

        [language] = args
        root = repository_root(__file__)
        files = _tool_files(root, env.get("CI_TOOL_GROUPS"))
        selected = _language_files(files, language)
        if not selected:
            print(f"No {language} tests in the selected groups.")
            record(f"{language}:empty", "success", env)
            return 0

        # Both language runners reconcile completed case IDs against their
        # input files before we attest that a group finished successfully.
        status = tool_tests.run(root, selected, resultclass=Results)
        for suite in _group_ids(selected, language):
            record(suite, "failure" if status else "success", env)
        return status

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


def run_tool_languages(env):
    """Run each language in its own process and reconcile both sets of receipts."""

    def run(language):
        # The child runners append to a fixed filename. Isolate their files
        # until both exit so a failed runner cannot hide the other's results.
        with tempfile.TemporaryDirectory(dir=env["RUNNER_TEMP"]) as directory:
            child = {**env, "RUNNER_TEMP": directory}
            process = subprocess.run(
                [
                    sys.executable,
                    "-m",
                    "Tools.CI.Sources.ci_observation",
                    "tools",
                    language,
                ],
                env=child,
                capture_output=True,
            )
            path = results_path(child)
            return language, process, path.read_bytes() if path.exists() else b""

    failed = False
    with ThreadPoolExecutor(max_workers=2) as workers:
        for language, process, results in workers.map(run, ("python", "ruby")):
            print(f"::group::{language.title()} tool tests", flush=True)
            sys.stdout.buffer.write(process.stdout)
            sys.stderr.buffer.write(process.stderr)
            sys.stderr.flush()
            print("::endgroup::", flush=True)
            with results_path(env).open("ab") as stream:
                stream.write(results)
            if process.returncode or not results:
                print(
                    f"{language} tool tests did not complete successfully",
                    file=sys.stderr,
                )
                failed = True
    return int(failed)


def main(args, env):
    identity(env)
    mode, *args = args
    if mode == "setup":
        from Tools.CI.Sources.tool_consumers import tool_setup

        setup = tool_setup(repository_root(__file__), env.get("CI_TOOL_GROUPS"))
        with Path(env["GITHUB_OUTPUT"]).open("a") as output:
            for name, required in setup.items():
                print(f"{name}={str(required).lower()}", file=output)
        return 0
    if mode == "checks":
        flags = _selection(env)
        commands = tool_checks(flags.get("tool_groups"), job=env["GITHUB_JOB"])
        for suite, command in commands.items():
            if suite == HELPERS:
                status = run_tests(HELPER_DISCOVERY, env)
            else:
                status = main(["run", suite, *command], env)
            if status:
                return status
        return 0
    if mode == "verify":
        return verify_job(repository_root(__file__), env)
    if mode == "models":
        return verify_job(repository_root(__file__), env, models=args)
    if mode == "tools" and not args:
        return run_tool_languages(env)
    if mode in {"tools", "unittest"}:
        return run_tests(args, env, tools=mode == "tools")
    if mode == "run":
        suite, *command = args
        if not command:
            from Tools.CI.Sources.ci_paths import REGION_COMMANDS

            command = REGION_COMMANDS[suite]
        status = subprocess.run(command).returncode
    elif mode == "result":
        status = int(args[1])
    else:
        raise ValueError("Unknown suite observation")
    record(args[0], "failure" if status else "success", env)
    return status


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:], os.environ))
