"""Guard required checks and the boundary before expensive runner allocation."""

import ast
from contextlib import nullcontext
from functools import cached_property
import json
import os
import re
import shlex
import shutil
from pathlib import Path
import tempfile
import subprocess
import unittest
from unittest.mock import patch

from Tools.Apple.ios_inputs import Graph
from Tools.CI import ios, ios_plan, mac_lint, validation
from Tools.repository import repository_root
from Tools.Testing.workflows import load_workflows

MR_REVIEW_HOST = "python3 -B -m Tools.Apple.mr_review"


def command_lines(script):
    """Count standalone commands. A fallback like `|| true` can hide a failure."""
    for line in script.replace("\\\n", " ").splitlines():
        words = shlex.shlex(line, posix=True, punctuation_chars=";&|")
        words.whitespace_split = True
        args = list(words)
        if args and not {";", "&&", "||", "|", "&"}.intersection(args):
            yield args


class CIWorkflowTests(unittest.TestCase):
    root = repository_root(__file__)

    @cached_property
    def setup_config(self):
        (workflow,) = load_workflows(".circleci/config.yml")
        return workflow

    @cached_property
    def circle(self):
        (workflow,) = load_workflows(".circleci/continue.yml")
        return workflow

    @cached_property
    def distribution(self):
        (workflow,) = load_workflows(".github/workflows/installer-distribute-app.yml")
        return workflow

    @staticmethod
    def condition(expression, substitutions):
        expression = expression.removeprefix("${{").removesuffix("}}")
        for source, value in substitutions.items():
            expression = expression.replace(source, repr(value))
        expression = expression.replace("&&", "and").replace("||", "or")
        expression = re.sub(r"!(?!=)", "not ", expression).strip()
        tree = ast.parse(expression, mode="eval")
        allowed = (
            ast.Expression,
            ast.BoolOp,
            ast.UnaryOp,
            ast.Compare,
            ast.Constant,
            ast.And,
            ast.Or,
            ast.Not,
            ast.Eq,
            ast.NotEq,
        )
        if not all(isinstance(node, allowed) for node in ast.walk(tree)):
            raise AssertionError(expression)
        return eval(compile(tree, "<job condition>", "eval"), {"__builtins__": {}})

    def test_ci_web_install_excludes_the_backlog_cli(self):
        web_lock = json.loads((self.root / "package-lock.json").read_text())
        self.assertFalse(
            any(
                f"/{path}".endswith("/node_modules/@schpet/linear-cli")
                for path in web_lock["packages"]
            )
        )

    def test_python_and_web_lint_includes_the_import_rules(self):
        scripts = json.loads((self.root / "package.json").read_text())["scripts"]
        self.assertIn("npm run lint:python", scripts["lint"])
        self.assertIn("npm run lint:imports", scripts["lint:python"])
        self.assertIn("Tools.Architecture.Tests.python_imports", scripts["test:lint"])

    def host_scripts(self, kind):
        for step in self.circle["jobs"]["test-macos"]["steps"]:
            if isinstance(step, dict) and kind in step:
                script = step[kind]
                if (
                    isinstance(script, dict)
                    and not {"when", "background"} & script.keys()
                ):
                    yield script

    def test_conditional_host_checks(self):
        scripts = [
            step["command"].strip()
            for step in self.host_scripts("run")
            if "MrReview" in step["command"] or "mr_review" in step["command"]
        ]
        self.assertEqual(len(scripts), 2)
        self.assertEqual(scripts[0], MR_REVIEW_HOST)
        for api, app in ((False, False), (True, False), (False, True), (True, True)):
            with (
                self.subTest(api=api, app=app),
                tempfile.TemporaryDirectory() as folder,
            ):
                root = Path(folder)
                (root / ".git").mkdir()
                for module in (
                    "Tools/Apple/mr_review.py",
                    "Tools/Apple/xcode.py",
                    "Tools/Testing/test_targets.py",
                    "Tools/process_group.py",
                    "Tools/repository.py",
                ):
                    (root / module).parent.mkdir(parents=True, exist_ok=True)
                    shutil.copyfile(self.root / module, root / module)
                for command in ("mise", "xcode"):
                    tool = root / command
                    tool.write_text(f'#!/bin/sh\necho {command} "$@"\n')
                    tool.chmod(0o755)
                expected = []
                runner = root / "Apple/Apps/MrReview/Tools/host_tests.py"
                runner.parent.mkdir(parents=True)
                runner.write_text('print("host tests")\n')
                if api:
                    package = root / "Apple/Apps/MrReview/API/Package.swift"
                    package.parent.mkdir(parents=True)
                    package.touch()
                    expected.append("host tests")
                if app:
                    source = root / "Apple/Apps/MrReview/App/Sources/Feature/File.swift"
                    source.parent.mkdir(parents=True)
                    source.touch()
                    expected.extend(
                        [
                            "xcode --no-open",
                            "mise exec -- tuist xcodebuild build -workspace StuffApps.xcworkspace -scheme MrReview -destination generic/platform=macOS,variant=Mac Catalyst CODE_SIGNING_ALLOWED=NO",
                        ]
                    )
                run = ["bash", "-eo", "pipefail", "-c", "\n".join(scripts)]
                env = {"PATH": f"{folder}:{os.defpath}"}
                output = subprocess.check_output(run, cwd=root, env=env, text=True)
                self.assertEqual(output.splitlines(), expected)
                if api and app:
                    # Hold stdin open so the writer cannot exit on its own before
                    # the check. Closing it also releases the writer on failure.
                    runner.write_text(
                        "import subprocess\n"
                        'print(subprocess.Popen(["cat"], stdout=subprocess.DEVNULL).pid)\n'
                        "raise SystemExit(53)\n"
                    )
                    with subprocess.Popen(
                        run,
                        cwd=root,
                        env=env,
                        stdin=subprocess.PIPE,
                        stdout=subprocess.PIPE,
                    ) as failure:
                        self.assertEqual(failure.wait(timeout=10), 53)
                        writer = int(failure.stdout.read())
                        with self.assertRaises(ProcessLookupError):
                            os.kill(writer, 0)
                if api and not app:
                    runner.unlink()
                    missing = subprocess.run(
                        run, cwd=root, env=env, capture_output=True, text=True
                    )
                    self.assertNotEqual(missing.returncode, 0)
                    self.assertIn("host_tests.py", missing.stderr)

    def test_both_controllers_check_the_same_generated_source_without_fallback(self):
        host = self.circle["jobs"]["test-macos"]
        self.assertEqual(
            host["environment"]["SOURCE_SHA"], "<< pipeline.git.revision >>"
        )
        checks = {s["result"]: s["command"] for s in self.host_scripts("check")}
        deployed = checks["deployed-controller"]
        proposed = checks["proposed-controller"]

        with tempfile.TemporaryDirectory(prefix="controller checks ") as directory:
            root = Path(directory).resolve()
            source = root / "installer-source"
            main = root / "installer-controller"
            module = Path("Tools/InstallerKit/signing_project.py")
            probe = "import sys\nprint(*sys.argv, sep='\\n')\n"
            for checkout in (source, main):
                (checkout / module).parent.mkdir(parents=True)
                (checkout / module).write_text(probe)

            def run(step):
                return subprocess.run(
                    ["bash", "-eo", "pipefail", "-c", step],
                    cwd=root,
                    env={"HOME": str(root), "PATH": os.defpath},
                    capture_output=True,
                    text=True,
                )

            for step, checkout in ((deployed, main), (proposed, source)):
                with self.subTest(controller=checkout.name):
                    result = run(step)
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(
                        result.stdout.splitlines(),
                        [str(checkout / module), "check", "--source", str(source)],
                    )
                    (checkout / module).write_text("raise SystemExit(1)\n")
                    self.assertNotEqual(run(step).returncode, 0)
                    (checkout / module).write_text(probe)

    def assert_validation_environment(self):
        jobs = self.circle["jobs"]
        linux = {"lint-web", "models", validation.VERIFIER}
        for role in validation.JOBS:
            job = jobs[role]
            machine = job["executor"]
            if role == "build-ios-tests":
                self.assertEqual(machine, "<< pipeline.parameters.ios_executor >>")
                machine = self.circle["parameters"]["ios_executor"]["default"]
            executor = self.circle["executors"][machine]
            self.assertIn("docker" if role in linux else "macos", executor, role)
            env = {**executor.get("environment", {}), **job.get("environment", {})}
            self.assertEqual(env.get("MISE_NO_HOOKS"), "1", role)

        # A warm cache can hide a missing install until the tool pins change.
        mac_steps = self.circle["commands"]["prepare_mac_checks"]["steps"]
        commands = [
            args
            for step in mac_steps
            if isinstance(step, dict)
            and "run" in step
            and step["run"].keys() <= {"name", "command"}
            for args in command_lines(step["run"]["command"])
        ]
        self.assertLess(
            commands.index(["mise", "install"]),
            commands.index(["mise", "env", "-s", "bash", ">>", "$BASH_ENV"]),
        )

        # A developer setup can install external skills or open local tools.
        # CI prepares only the dependencies each group uses.
        for name in ("lint-mac", "test-tools", "test-macos", "models", "lint-web"):
            first = "prepare_linux_checks" if name in linux else "prepare_mac_checks"
            steps = jobs[name]["steps"]
            self.assertEqual(steps[0], first, name)
            preparation = self.circle["commands"][first]
            for forbidden in ("./setup", "./sync-agents --install"):
                self.assertNotIn(forbidden, json.dumps([preparation, steps]), name)
            if name in ("lint-mac", "test-tools"):
                self.assertEqual(
                    steps[1],
                    {"run": "mise exec -- python -EsB -m Tools.Python.prepare"},
                )

    def test_full_validation(self):
        # CircleCI can resolve its configuration separately from the checkout.
        # Accept different revisions with the same workflow. Never execute a
        # script from an unverified configuration revision in the fixtures.
        revision = os.environ.get("VALIDATION_CONFIG_SHA")
        if revision is not None or os.environ.get("CIRCLECI") == "true":
            self.assertRegex(revision or "", r"^[0-9a-f]{40}$")
            for file in ("config.yml", "continue.yml", "setup.py"):
                path = ".circleci/" + file
                configured = subprocess.check_output(
                    ["git", "--no-replace-objects", "show", f"{revision}:{path}"],
                    cwd=self.root,
                )
                self.assertEqual(
                    configured,
                    (self.root / path).read_bytes(),
                    f"Update this branch. CircleCI loaded a different {file}.",
                )
        config = self.circle
        self.assert_validation_environment()
        jobs = config["jobs"]
        workflows = config["workflows"]
        full = workflows["PR validation"]["jobs"]
        for name in (
            "Selected main validation",
            "Full main validation",
            "Manual validation",
        ):
            self.assertEqual(workflows[name]["jobs"], full, name)
        self.assertEqual(
            workflows["Upper lint"]["jobs"],
            [
                {"lint-mac": {"name": "lint-mac (upper)"}},
                {
                    "lint-web": {
                        "name": "lint-web (upper)",
                        "full": False,
                        "requires": ["lint-mac (upper)"],
                    }
                },
            ],
        )
        labels = {
            name: f"{name} (<< pipeline.event.name >>)" for name in validation.JOBS
        }
        dependencies = {}
        for item in full:
            ((name, options),) = item.items()
            self.assertNotIn(name, dependencies)
            self.assertTrue(set(options) <= {"name", "requires", "filters"}, name)
            if name not in ("build-ios-tests", "test-ios", "snapshot"):
                self.assertNotIn("filters", options, name)
            self.assertEqual(options["name"], labels[name])
            dependencies[name] = sorted(options.get("requires", []))

        # Only the native workers and verifier should wait for another job.
        expected = {role: [] for role in labels}
        for worker in ("test-ios", "snapshot"):
            expected[worker] = [labels["build-ios-tests"]]
            self.assertIn("publish_results", jobs[worker]["steps"])
        expected[validation.VERIFIER] = sorted(
            label for role, label in labels.items() if role != validation.VERIFIER
        )
        self.assertEqual(dependencies, expected)
        self.assertEqual(
            jobs[validation.VERIFIER]["environment"]["VALIDATION_EVENT"],
            "<< pipeline.event.name >>",
        )
        for name in ("test-tools", validation.VERIFIER):
            self.assertEqual(
                jobs[name]["environment"]["VALIDATION_CONFIG_SHA"],
                "<< pipeline.config.sha >>",
            )

        for name in ("check", "run_with_timeout"):
            run = config["commands"][name]["steps"][0]["run"]
            self.assertNotIn("when", run, name)
            self.assertNotIn("background", run, name)
        # An early step halt ends a CircleCI job successfully. The verifier
        # has only its verified checkout, the workspace and the actual check.
        checkout, attach, final, timing = jobs[validation.VERIFIER]["steps"]
        self.assertEqual(checkout, "checkout_without_lfs")
        self.assertEqual(attach, {"attach_workspace": {"at": ".build/ci-test-build"}})
        self.assertIn("run", final)
        host = jobs["test-macos"]["executor"]
        self.assertIn("pipefail", config["executors"][host]["shell"].split())
        self.assertEqual(
            timing,
            {
                "store_artifacts": {
                    "path": "ios-timings.json",
                    "destination": "ios-timings.json",
                }
            },
        )

        # Match entire steps. Looking for individual lines accepts unreachable
        # commands inside a successful shell condition.
        self.assertEqual(
            jobs["lint-mac"]["steps"][2:],
            [
                "restore_swift_packages",
                {
                    "check": {
                        "result": "lint-mac",
                        "command": "python3 -B -m Tools.CI.mac_lint",
                    }
                },
                "share_checks",
            ],
        )
        for name, required in {
            "lint-web": ["mise exec -- npm ci", "mise exec -- npm run lint"],
            "models": ["./tla-check"],
            "architecture": ["bash Tools/Architecture/bumper.sh"],
            "test-tools": [
                "mise exec -- npm ci",
                "python3 -B -m Tools.Architecture.direct_imports",
                'Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests --report "ci-test-build/checks/$CIRCLE_WORKFLOW_JOB_ID.json" </dev/null',
                "python3 -B -m Tools.InstallerKit.fastlane_tests",
                "python3 -B -m Tools.InstallerKit.catalog_project test",
                "python3 -m Tools.Testing.run_unittests .circleci/Tests",
                "mise exec -- ./Apple/Apps/Where/RegionKit/regions check",
                'mise exec -- "$RUNNER_TEMP/regionkit-gis/bin/python" -B -m Tools.Testing.run_unittests Apple/Apps/Where/RegionKit/Tools/Tests/GIS',
                "./snapshot-shards check",
            ],
            "test-macos": [
                "python3 -B -m Tools.Testing.run_unittests Apple/Shared/CreditKit/Tools/Tests/Host 2>&1 | tee test-output-host/credit.log",
                "python3 -B -m Tools.Testing.run_unittests Apple/Apps/Where/Tools/Tests/Host 2>&1 | tee test-output-host/backup.log",
                "python3 -B -m Tools.Apple.macros",
                MR_REVIEW_HOST,
            ],
            "test-web": [
                'python3 -m Tools.CI.web_worker --started "$WEB_STARTED" --output ci-web-results'
            ],
            validation.VERIFIER: [
                "timeout 120s python3 -B .circleci/verify_coverage.py"
            ],
        }.items():
            actual = []
            for step in jobs[name]["steps"]:
                if not isinstance(step, dict):
                    continue
                run = (
                    step.get("run") or step.get("check") or step.get("run_with_timeout")
                )
                if isinstance(run, dict):
                    if not run.keys() <= {
                        "name",
                        "command",
                        "result",
                        "step_name",
                        "seconds",
                    }:
                        continue
                    run = run["command"]
                if run:
                    actual.append(run.strip())
            for command in required:
                with self.subTest(job=name, command=command):
                    self.assertIn(command, actual)
        lint = jobs["lint-web"]
        tools = {"node", "ruff", "python", "uv"}
        self.assertLessEqual(
            tools, set(lint["environment"]["MISE_ENABLE_TOOLS"].split(","))
        )
        self.assert_circle_command("lint-web", "mise install", *tools)
        self.assertIs(lint["parameters"]["full"]["default"], True)
        (rules,) = [
            step["when"]
            for step in lint["steps"]
            if isinstance(step, dict) and "when" in step
        ]
        self.assertEqual(rules["condition"], "<< parameters.full >>")
        self.assertEqual(
            rules["steps"][0]["check"]["command"], "mise exec -- npm run test:lint"
        )

    def test_circleci_event_matrix(self):
        circle = self.circle
        workflows = circle["workflows"]
        self.assertNotIn("setup", circle)

        def triggered(
            event,
            branch="main",
            *,
            config=None,
            target="",
            title="",
            flags=(),
            mode=None,
        ):
            values = {
                "pipeline.event.name": event,
                "pipeline.git.branch": branch,
                "pipeline.config.ref": f"refs/heads/{config or branch}",
                "pipeline.event.github.pull_request.base.ref": target,
                **{
                    f"pipeline.parameters.{key}": "true"
                    if key in flags
                    else parameter["default"]
                    for key, parameter in circle["parameters"].items()
                },
            }

            if mode:
                values["pipeline.parameters.ios_mode"] = mode

            def enabled(entries):
                result = []
                for name, workflow in entries.items():
                    guard = re.sub(
                        r"pipeline\.event\.github\.pull_request\.title matches /([^/]+)/",
                        lambda match: repr(bool(re.fullmatch(match[1], title))),
                        workflow["when"],
                    )
                    if self.condition(" ".join(guard.splitlines()), values):
                        result.append(name)
                return result

            actual = enabled(workflows)
            route = (
                "Plan iOS"
                if event == "push" or "PR validation" in actual
                else "Prepare workflow"
            )
            self.assertEqual(
                enabled(self.setup_config["workflows"]),
                [route] if actual else [],
                values,
            )
            return actual

        for target, workflow in (("main", "PR validation"), ("parent", "Upper lint")):
            with self.subTest(target=target):
                self.assertEqual(
                    triggered("pull_request", "topic", target=target), [workflow]
                )
                self.assertEqual(
                    triggered(
                        "pull_request", "topic", target=target, title="[nO-Ci] draft"
                    ),
                    [],
                )
        self.assertEqual(triggered("push", title="NO-CI"), ["Full main validation"])
        for mode in ("focused", "empty"):
            self.assertEqual(triggered("push", mode=mode), ["Selected main validation"])
        self.assertEqual(triggered("push", "topic"), [])
        self.assertEqual(triggered("push", ""), [])
        self.assertEqual(triggered("api"), [])
        self.assertEqual(
            triggered("api", "topic", flags=("manual_full_gate",)),
            ["Manual validation"],
        )
        self.assertEqual(
            triggered("schedule"), ["Full main validation", "Daily Where Audiences"]
        )
        self.assertEqual(
            triggered("schedule", mode="covered"), ["Daily Where Audiences"]
        )
        self.assertEqual(triggered("schedule", "topic", config="main"), [])
        self.assertEqual(triggered("schedule", config="topic"), [])

        for flag, name in (
            ("installer_archive", "Installer Archive"),
            ("flyover_export", "Flyover Export"),
        ):
            with self.subTest(workflow=name):
                self.assertEqual(triggered("api", flags=(flag,)), [name])
                self.assertEqual(
                    triggered("api", "topic", config="main", flags=(flag,)), []
                )
                self.assertEqual(triggered("api", config="topic", flags=(flag,)), [])
                self.assertEqual(
                    triggered("push", flags=(flag,)), ["Full main validation"]
                )
                self.assertNotIn(
                    "Manual validation",
                    triggered("api", flags=(flag, "manual_full_gate")),
                )

    def assert_circle_command(self, job, command, *flags):
        prefix = command.split()
        matches = []
        for index, step in enumerate(self.circle["jobs"][job]["steps"]):
            if not isinstance(step, dict):
                continue
            run = step.get("run") or step.get("run_with_timeout")
            if isinstance(run, dict) and (
                run.get("when") not in (None, "always") or "background" in run
            ):
                continue
            script = run["command"] if isinstance(run, dict) else run or ""
            for args in command_lines(script):
                if args[: len(prefix)] == prefix and set(flags).issubset(args):
                    matches.append((index, args))
        self.assertTrue(matches, f"{job} did not invoke {command} with {flags}")
        return matches

    def test_native_jobs_cover_both_schemes_and_all_workers(self):
        jobs = self.circle["jobs"]
        for name, action in {
            "build-ios-tests": "build --shared --request .build/ios-request.json",
            "test-ios": "units --shared",
            "snapshot": "snapshots --shared",
        }.items():
            [timed] = [
                step["run_with_timeout"]
                for step in jobs[name]["steps"]
                if "run_with_timeout" in step
            ]
            self.assertEqual(
                timed["command"], "python3 -B -m Tools.CI.ios_run " + action
            )
            for key, parameter in (
                ("IOS_LAYOUT", "ios_layout"),
                ("IOS_MODE", "ios_mode"),
                ("IOS_REQUEST_DIGEST", "ios_digest"),
            ):
                self.assertEqual(
                    jobs[name]["environment"][key],
                    f"<< pipeline.parameters.{parameter} >>",
                )
        shards = json.loads((self.root / ".circleci/snapshot-shards.json").read_text())[
            "shards"
        ]
        self.assertEqual(jobs["snapshot"]["parallelism"], len(shards) + 1)
        for layout in ("none", "serial", "sharded"):
            values = {"pipeline.parameters.ios_layout": layout}
            roles = set()
            for item in self.circle["workflows"]["PR validation"]["jobs"]:
                [(name, options)] = item.items()
                if "filters" not in options or self.condition(
                    options["filters"], values
                ):
                    roles.add(name)
            self.assertEqual(roles, validation.expected_jobs(layout))
        [audiences] = self.circle["workflows"]["Daily Where Audiences"]["jobs"]
        self.assertEqual(set(audiences), {"build-where-audiences"})
        self.assertLessEqual(set(audiences["build-where-audiences"]), {"name"})
        self.assertEqual(jobs["build-where-audiences"]["parallelism"], 2)
        for name in ("build-ios-tests", "build-where-audiences", "test-macos"):
            self.assertIn(
                "ruby", jobs[name]["environment"]["MISE_DISABLE_TOOLS"].split(",")
            )

    def test_swift_checks_run_both_commands_before_reporting_success(self):
        app = "Apps/Reader"
        graph = Graph({app: set()}, {}, {app: {}}, {app}, set(), set(), set())
        with (
            patch.object(
                ios,
                "files_at",
                side_effect=[{}, {"Plans/example.md": "100644 blob new"}],
            ),
            patch.object(ios_plan, "git"),
            patch.object(ios_plan, "install"),
            patch.object(
                ios, "checkout", side_effect=lambda root, ref: nullcontext(root / ref)
            ),
            patch.object(ios, "evaluate", return_value=graph),
            patch.object(subprocess, "run") as run,
        ):
            work = ios_plan.plan({"base": "base", "merge": "merge"})
            self.assertEqual(work["mode"], "empty")
            self.assertEqual(work["swiftChecks"], ["layout", "implicit"])
            layout, dependencies = run.call_args_list
            self.assertEqual(
                layout.args[0][1:], ["-B", "-m", "Tools.Architecture.swift_layout_lint"]
            )
            self.assertEqual(
                dependencies.args[0],
                "mise exec -- tuist inspect dependencies --only implicit".split(),
            )
            for command in (layout, dependencies):
                self.assertEqual(command.kwargs["cwd"], self.root / "merge")
                self.assertIs(command.kwargs["check"], True)

    def test_only_setup_can_supply_the_frozen_decision(self):
        setup = self.setup_config
        self.assertIs(setup["setup"], True)
        self.assertEqual(
            setup["parameters"],
            {
                k: v
                for k, v in self.circle["parameters"].items()
                if not k.startswith("ios_")
            },
        )
        for workflow, machine in (("Plan iOS", "mac"), ("Prepare workflow", "linux")):
            self.assertEqual(
                setup["workflows"][workflow]["jobs"], [{"route": {"machine": machine}}]
            )
        route = setup["jobs"]["route"]
        jobs = self.circle["jobs"]
        for job in (route, jobs["build-ios-tests"], jobs["verify-validation"]):
            self.assertEqual(
                job["environment"]["CI_BRANCH"], "<< pipeline.git.branch >>"
            )
        self.assertNotIn("context", route)
        self.assertNotIn("cache", json.dumps(route))
        plan, original, place, schedule, submit = route["steps"]
        for step, operation in ((plan, "plan"), (place, "place")):
            script = step["run"]["command"]
            self.assertEqual(script.splitlines()[0], "unset CIRCLE_CONTINUATION_KEY")
            self.assertTrue(
                script.strip().endswith("python3 -IS setup.py " + operation)
            )
        self.assertEqual(
            original, {"store_artifacts": {"path": "ios", "destination": "ios"}}
        )
        self.assertEqual(
            schedule,
            {
                "store_artifacts": {
                    "path": "schedule.json",
                    "destination": "ios/schedule.json",
                }
            },
        )
        self.assertEqual(submit["run"]["command"], "exec python3 -IS setup.py submit")
        self.assertIn("-u BASH_ENV", submit["run"]["shell"])

    def test_a_failed_check_cannot_reach_the_completion_step(self):
        run, record = self.circle["commands"]["check"]["steps"]
        self.assertIn("record_check", record)
        step = run["run"]
        self.assertEqual(
            step["environment"]["CHECK_COMMAND"], "<< parameters.command >>"
        )
        command = step["command"].replace("<< parameters.seconds >>", "5")
        result = subprocess.run(
            ["bash", "-eo", "pipefail", "-c", command],
            cwd=self.root,
            env={"PATH": os.defpath, "CHECK_COMMAND": "(exit 43) | cat\necho passed"},
            capture_output=True,
        )
        self.assertEqual(result.returncode, 43, result.stderr)
        self.assertNotIn(b"passed", result.stdout)

    def test_ownership_failure_fails_mac_lint(self):
        with (
            patch.object(mac_lint, "unchanged_checkout", return_value=nullcontext()),
            patch.object(mac_lint, "subprocess") as installer,
            patch.object(mac_lint.lint.process_group, "run") as command,
        ):

            def check(args, **kwargs):
                status = 37 if "Tools.Architecture.ownership" in args else 0
                return subprocess.CompletedProcess(args, status)

            command.side_effect = check
            self.assertEqual(mac_lint.run("verified"), 37)
            installer.run.assert_called_once()

    def test_workers_keep_their_wall_time_budgets(self):
        for job, budget in {
            "test-web": 1800,
            "export-flyover": 3600,
            "build-ios-tests": 2700,
            "test-ios": 2700,
            "build-where-audiences": 2700,
            "snapshot": 3600,
        }.items():
            steps = self.circle["jobs"][job]["steps"]
            timed = [
                s["run_with_timeout"]
                for s in steps
                if isinstance(s, dict) and "run_with_timeout" in s
            ]
            self.assertEqual([step["seconds"] for step in timed], [budget], job)

    def test_timed_step_enforces_deadline_and_preserves_pipeline_failure(self):
        (step,) = self.circle["commands"]["run_with_timeout"]["steps"]
        template = step["run"]["command"].replace("<< parameters.seconds >>", "1")
        for command, expected in (
            ("sleep 4", 124),
            ("false; echo passed", 1),
            ("set -o pipefail; (exit 53) | cat", 53),
        ):
            with self.subTest(command=command), tempfile.TemporaryDirectory() as home:
                script = template.replace("<< parameters.command >>", command)
                result = subprocess.run(
                    ["/bin/bash", "-eo", "pipefail", "-c", script],
                    cwd=self.root,
                    env={"HOME": home, "PATH": os.defpath},
                    capture_output=True,
                    text=True,
                    timeout=10,
                )
                self.assertEqual(result.returncode, expected, result.stderr)

    def test_circle_builder_generates_without_opening_and_propagates_failure(self):
        steps = self.circle["commands"]["generate_project"]["steps"]
        generate = next(
            step["run"]["command"]
            for step in steps
            if isinstance(step, dict)
            and step.get("run", {}).get("name")
            == "Generate project and resolve Swift packages"
        )
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            launcher = root / "xcode"
            launcher.write_text('#!/bin/sh\necho "$*" > arguments\nexit 43\n')
            launcher.chmod(0o755)
            result = subprocess.run(
                ["bash", "-eo", "pipefail", "-c", generate],
                cwd=root,
                env={"PATH": os.environ["PATH"], "TEST_WORKDIR": directory},
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 43, result.stderr)
            self.assertEqual((root / "arguments").read_text(), "--no-open\n")

    def test_checkout_accepts_only_the_expected_merge_or_exact_push(self):
        step = self.circle["commands"]["checkout_without_lfs"]["steps"][0]["run"]
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "source"
            source.mkdir()

            def git(*args):
                return subprocess.check_output(
                    [
                        "git",
                        "-c",
                        "user.name=Test",
                        "-c",
                        "user.email=test@example.invalid",
                        "-c",
                        "commit.gpgsign=false",
                        "-c",
                        "core.hooksPath=/dev/null",
                        *args,
                    ],
                    cwd=source,
                    text=True,
                ).strip()

            git("init", "-q", "-b", "topic")
            checker = source / ".circleci/verify_stack.py"
            checker.parent.mkdir()
            checker.write_text('raise SystemExit("rejected by main")\n')
            git("add", ".circleci")
            git("commit", "-qm", "base")
            # Main advanced since the PR opened. GitHub can still report the
            # old base in the event while serving the current merge ref.
            reported = git("rev-parse", "HEAD")
            base = git("commit-tree", "HEAD^{tree}", "-p", reported, "-m", "new main")
            checker.write_text("pass\n")
            xcode = source / "xcode"
            xcode.write_text(
                '#!/bin/sh\nset -e\ntest "$*" = --no-open\ngit rev-parse HEAD > generated\n'
            )
            xcode.chmod(0o755)
            git("add", "xcode")
            git("commit", "-qam", "topic")
            head = git("rev-parse", "HEAD")
            merge = git(
                "commit-tree", "HEAD^{tree}", "-p", base, "-p", head, "-m", "PR"
            )
            git("update-ref", "refs/pull/7/merge", merge)
            earlier_merge = git(
                "commit-tree", "HEAD^{tree}", "-p", base, "-p", head, "-m", "Earlier PR"
            )
            for event, target, proposed, revision, pinned, expected in (
                ("pull_request", base, head, head, merge, merge),
                ("pull_request", base, head, head, earlier_merge, None),
                ("upper", base, head, head, "", None),
                ("pull_request", head, head, head, merge, None),
                ("pull_request", base, base, base, merge, None),
                ("pull_request", base, head, base, merge, None),
                ("push", "", "", base, base, base),
                ("api", "", "", base, base, base),
                ("api", "", "", head, head, None),
            ):
                with self.subTest(
                    event=event,
                    target=target,
                    proposed=proposed,
                    revision=revision,
                    pinned=pinned,
                ):
                    work = tempfile.mkdtemp(dir=root)
                    git("update-ref", "refs/heads/main", target or base)
                    # Resolve the actual bindings. Injecting CI_EVENT directly
                    # would miss a config that always executes the push path.
                    values = {
                        "<< pipeline.git.repo_url >>": str(source),
                        "<< pipeline.parameters.ios_merge >>": pinned,
                        "<< pipeline.event.name >>": "pull_request"
                        if event == "upper"
                        else event,
                        "<< pipeline.config.sha >>": base,
                        "<< pipeline.parameters.manual_full_gate >>": "true"
                        if event == "api"
                        else "false",
                        "<< pipeline.event.github.pull_request.base.ref >>": "parent"
                        if event == "upper"
                        else "main",
                        "<< pipeline.event.github.pull_request.base.sha >>": reported,
                        "<< pipeline.event.github.pull_request.head.sha >>": proposed,
                        "<< pipeline.git.revision >>": revision,
                        "<< pipeline.event.github.pull_request.number >>": "7",
                    }
                    env = {
                        key: values[binding]
                        for key, binding in step["environment"].items()
                    }
                    bash_env = Path(work) / ".bash_env"
                    env["BASH_ENV"] = str(bash_env)
                    result = subprocess.run(
                        ["bash", "-c", step["command"]],
                        cwd=work,
                        env=env,
                        capture_output=True,
                    )
                    self.assertEqual(
                        result.returncode == 0, bool(expected), result.stderr
                    )
                    if pinned == earlier_merge:
                        self.assertFalse((Path(work) / ".circleci").exists())
                    if event == "upper":
                        self.assertIn(b"rejected by main", result.stderr)
                        self.assertFalse((Path(work) / ".circleci").exists())
                    if expected:
                        self.assertIn(
                            f"export CI_VERIFIED_REVISION={expected}",
                            bash_env.read_text().splitlines(),
                        )
                        self.assertEqual(
                            subprocess.check_output(
                                ["git", "rev-parse", "HEAD"], cwd=work, text=True
                            ).strip(),
                            expected,
                        )
                        if event == "pull_request":
                            self.assert_unsigned_generation(root, work, base, head)

    def assert_unsigned_generation(self, home, merge, base, head):
        # Reuse the real merge checkout. Only the external tools are stand-ins.
        (generate,) = [
            s["command"]
            for s in self.host_scripts("run")
            if "installer-source" in s["command"]
        ]
        mise = home / "mise"
        mise.write_text("#!/bin/sh\nexit 0\n")
        mise.chmod(0o755)
        subprocess.run(
            ["bash", "-eo", "pipefail", "-c", generate],
            cwd=merge,
            env={"HOME": str(home), "PATH": f"{home}:{os.defpath}", "SOURCE_SHA": head},
            capture_output=True,
            check=True,
        )
        self.assertEqual(
            (home / "installer-source/generated").read_text().strip(), head
        )
        controller = home / "installer-controller"
        self.assertEqual(
            subprocess.check_output(
                ["git", "rev-parse", "HEAD"], cwd=controller, text=True
            ).strip(),
            base,
        )

    def test_upper_lint_rejects_moved_merges_and_old_attempts(self):
        (upper,) = [
            step["unless"]
            for step in self.circle["jobs"]["lint-web"]["steps"]
            if isinstance(step, dict) and "unless" in step
        ]
        self.assertEqual(upper["condition"], "<< parameters.full >>")
        attach, compare = upper["steps"]
        step = compare["run"]
        self.assertEqual(step.keys(), {"name", "command", "environment"})
        self.assertEqual(step["environment"]["CONFIG_SHA"], "<< pipeline.config.sha >>")
        workspace = attach["attach_workspace"]["at"]
        with tempfile.TemporaryDirectory() as folder:
            record = Path(folder) / "checks/lint-mac"
            record.parent.mkdir()
            head = subprocess.check_output(
                ["git", "rev-parse", "HEAD"], cwd=self.root, text=True
            ).strip()
            for attempt, merge, config in (
                ("current", head, "config"),
                ("past", head, "config"),
                ("current", "moved", "config"),
                ("current", head, "previous"),
            ):
                with self.subTest(attempt=attempt, merge=merge, config=config):
                    record.write_text(f"{attempt} job {merge} {config}\n")
                    result = subprocess.run(
                        [
                            "bash",
                            "-e",
                            "-c",
                            step["command"].replace(workspace, folder),
                        ],
                        cwd=self.root,
                        env={
                            "PATH": os.defpath,
                            "CIRCLE_WORKFLOW_ID": "current",
                            "CONFIG_SHA": "config",
                        },
                        capture_output=True,
                    )
                    expected = (attempt, merge, config) == ("current", head, "config")
                    self.assertEqual(result.returncode == 0, expected, result.stderr)

    def test_superseded_main_halts_only_after_uploading_its_marker(self):
        steps = self.circle["jobs"]["archive-app"]["steps"]
        upload = next(
            i
            for i, step in enumerate(steps)
            if isinstance(step, dict) and "store_artifacts" in step
        )
        marker_dir = steps[upload]["store_artifacts"]
        self.assertEqual(
            marker_dir,
            {"path": "/tmp/installer-archive/eligibility", "destination": "installer"},
        )
        prepare = steps[upload - 1]["run"]["command"]
        self.assertIn('mkdir -p "$RUNNER_TEMP/eligibility"', prepare)
        self.assertIn(
            '--superseded-marker "$RUNNER_TEMP/eligibility/superseded-main"', prepare
        )
        halt = steps[upload + 1]["run"]["command"]
        for stale in (False, True):
            with self.subTest(stale=stale), tempfile.TemporaryDirectory() as temporary:
                directory = Path(temporary) / "eligibility"
                directory.mkdir()
                if stale:
                    (directory / "superseded-main").write_text("superseded commit")
                output = subprocess.check_output(
                    [
                        "bash",
                        "-eu",
                        "-c",
                        'RUNNER_TEMP=$1; circleci-agent() { [[ "$*" == "step halt" ]] && echo halted; }; '
                        + halt,
                        "test",
                        temporary,
                    ],
                    # SSH variables can make even noninteractive Bash read a
                    # machine's .bashrc before it evaluates the workflow.
                    env={"PATH": os.defpath},
                    text=True,
                )
                self.assertEqual(output.strip(), "halted" if stale else "")

    def test_archive_always_cleans_up_before_uploading_only_the_verified_ipa(self):
        steps = self.circle["jobs"]["archive-app"]["steps"]
        # The earlier eligibility marker and the IPA are the only allowed uploads.
        marker, ipa = [
            index for index, step in enumerate(steps) if "store_artifacts" in step
        ]
        self.assertEqual(
            steps[ipa]["store_artifacts"],
            {
                "path": "/tmp/installer-archive/output/app.ipa",
                "destination": "installer/app.ipa",
            },
        )

        def step_for(command, *, exact=False):
            matches = self.assert_circle_command("archive-app", command)
            self.assertEqual(len(matches), 1, f"Expected one invocation of {command}")
            index, arguments = matches[0]
            if exact:
                self.assertEqual(arguments, command.split())
            return index

        install = step_for("mise install")
        prepare = step_for("bash .github/installer-signing.sh prepare", exact=True)
        archive = step_for("./signing archive")
        validate = step_for(
            "python3 -m Tools.InstallerKit.circleci_archive stage $RUNNER_TEMP/output"
        )
        cleanup = step_for("bash .github/installer-signing.sh cleanup", exact=True)
        self.assertEqual(steps[cleanup]["run"]["when"], "always")
        # A superseded build halts after the marker.
        self.assertLess(marker + 1, install)
        self.assertLess(install, prepare)
        self.assertLess(prepare, archive)
        self.assertLess(archive, validate)
        self.assertLess(validate, cleanup)
        self.assertLess(cleanup, ipa)

    def test_distribution_plans_once_and_serializes_manual_and_event_runs(self):
        (parent,) = load_workflows(".github/workflows/installer-distribution.yml")
        lock = parent["concurrency"]
        self.assertIn(
            "github.event.pull_request.number || github.event.inputs.pull_request || 'main'",
            lock["group"],
        )
        self.assertFalse(lock["cancel-in-progress"])
        self.assertEqual(lock["queue"], "max")
        jobs = parent["jobs"]
        self.assertEqual(set(jobs), {"plan", "retire", "distribute"})
        self.assertNotIn("plan", self.distribution["jobs"])
        self.assertEqual(jobs["plan"]["runs-on"], "ubuntu-latest")
        self.assertEqual(parent["permissions"]["actions"], "read")
        self.assertEqual(parent["permissions"]["contents"], "read")
        self.assertNotIn("permissions", jobs["plan"])
        for name, action in (("retire", "retire"), ("distribute", "publish")):
            self.assertEqual(jobs[name]["needs"], "plan")
            self.assertIn(f"needs.plan.outputs.action == '{action}'", jobs[name]["if"])
        # Without an explicit status function GitHub silently requires success()
        # and a blocked sibling prevents every otherwise valid archive.
        gate = jobs["distribute"]["if"]
        self.assertIn("!cancelled()", gate)
        for action, status, blocked, cancelled, expected in (
            ("publish", "success", "", False, True),
            ("publish", "failure", "throw", False, True),
            ("publish", "failure", "", False, False),
            ("publish", "failure", "throw", True, False),
            ("skip", "failure", "throw", False, False),
            ("retire", "success", "", False, False),
        ):
            self.assertEqual(
                self.condition(
                    gate,
                    {
                        "needs.plan.outputs.action": action,
                        "needs.plan.result": status,
                        "needs.plan.outputs.blocked": blocked,
                        "cancelled()": cancelled,
                    },
                ),
                expected,
            )
        self.assertEqual(
            jobs["plan"]["steps"][-1]["if"], "steps.plan.outputs.blocked != ''"
        )
        self.assertNotIn("strategy", jobs["retire"])
        self.assertFalse(jobs["distribute"]["strategy"]["fail-fast"])
        self.assertEqual(
            jobs["distribute"]["strategy"]["matrix"]["app"],
            "${{ fromJSON(needs.plan.outputs.apps) }}",
        )
        for key in ("sha", "channel"):
            self.assertEqual(
                jobs["distribute"]["with"][key], "${{ needs.plan.outputs." + key + " }}"
            )
        for job in (jobs["plan"], jobs["retire"], *self.distribution["jobs"].values()):
            checkout = job["steps"][0]
            self.assertEqual(checkout["with"]["ref"], "main")
            self.assertFalse(checkout["with"]["persist-credentials"])

    def test_archive_handoff_routes_ready_skipped_and_failed_jobs(self):
        jobs = self.distribution["jobs"]
        archive = jobs["archive"]
        steps = archive["steps"]
        self.assertEqual(
            archive["outputs"]["outcome"], "${{ steps.archive.outputs.outcome }}"
        )
        controller = next(step for step in steps if step.get("id") == "archive")
        self.assertIn('--github-output "$GITHUB_OUTPUT"', controller["run"])
        cleanup = next(
            step for step in steps if "--clear-superseded" in step.get("run", "")
        )
        upload = next(
            step for step in steps if "upload-artifact" in step.get("uses", "")
        )
        self.assertEqual(cleanup["if"], "steps.archive.outputs.outcome == 'superseded'")
        self.assertEqual(upload["if"], "steps.archive.outputs.outcome == 'archived'")
        self.assertEqual(upload["with"]["if-no-files-found"], "error")
        # GitHub adds an implicit success check without a status function.
        # Evaluating the remaining expression alone would miss that regression.
        failure = jobs["publication-failed"]["if"]
        self.assertRegex(failure.strip(), r"^always\(\)\s*&&")
        for result, outcome, publish, expected in (
            ("success", "archived", "success", [True, False]),
            ("success", "archived", "failure", [True, True]),
            ("success", "superseded", "skipped", [False, False]),
            ("failure", "superseded", "skipped", [False, True]),
            ("failure", "", "skipped", [False, True]),
            ("success", "", "skipped", [False, True]),
        ):
            with self.subTest(result=result, outcome=outcome, publish=publish):
                values = {
                    "always()": True,
                    "needs.archive.result": result,
                    "needs.archive.outputs.outcome": outcome,
                    "needs.publish.result": publish,
                }
                actual = [
                    self.condition(jobs["publish"]["if"], values),
                    self.condition(failure, values),
                ]
                self.assertEqual(actual, expected)

    def test_archive_requires_signing_but_flyover_runs_unsigned_and_serially(self):
        archive = self.circle["workflows"]["Installer Archive"]["jobs"][0]
        export = self.circle["workflows"]["Flyover Export"]["jobs"][0]
        self.assertNotIn("context", export["export-flyover"])
        worker = self.circle["jobs"]["export-flyover"]
        self.assertNotIn("context", worker)
        self.assertNotIn("parallelism", worker)
        self.assertEqual(
            set(worker["environment"]["MISE_DISABLE_TOOLS"].split(",")),
            {"node", "ruby"},
        )
        self.assert_circle_command(
            "export-flyover", "python3 -m Tools.Flyover.flyover_ci", "--artifacts"
        )
        self.assertEqual(
            archive["archive-app"]["context"], "where-distribution-signing"
        )
