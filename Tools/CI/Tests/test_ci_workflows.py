"""Guard required checks and the boundary before expensive runner allocation."""

import ast
import json
import os
import re
import shlex
from pathlib import Path
import tempfile
import subprocess
import unittest

from Tools.CI import validation
from Tools.repository import repository_root
from Tools.Testing.workflows import load_workflows, parse_workflow


def command_lines(script):
    """Count standalone commands. A fallback like `|| true` can hide a failure."""
    for line in script.replace("\\\n", " ").splitlines():
        words = shlex.shlex(line, posix=True, punctuation_chars=";&|")
        words.whitespace_split = True
        args = list(words)
        if args and not {";", "&&", "||", "|", "&"}.intersection(args):
            yield args


class CIWorkflowTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        root = repository_root(__file__)
        cls.root = root
        cls.web_lock = json.loads((root / "package-lock.json").read_text())
        cls.github, cls.circle, cls.distribution = load_workflows(
            ".github/workflows/ci.yml",
            ".circleci/config.yml",
            ".github/workflows/installer-distribute-app.yml",
        )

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
        self.assertFalse(
            any(
                f"/{path}".endswith("/node_modules/@schpet/linear-cli")
                for path in self.web_lock["packages"]
            )
        )

    def test_lint_job_enables_and_installs_the_python_and_web_tools(self):
        job = self.github["jobs"]["test-web"]
        required = {"node", "ruff", "python", "uv"}
        self.assertLessEqual(required, set(job["env"]["MISE_ENABLE_TOOLS"].split(",")))
        setup = next(
            step
            for step in job["steps"]
            if step.get("uses", "").startswith("jdx/mise-action@")
        )
        self.assertLessEqual(required, set(setup["with"]["install_args"].split()))
        scripts = json.loads((self.root / "package.json").read_text())["scripts"]
        self.assertIn("npm run lint:python", scripts["lint"])
        self.assertIn("npm run lint:imports", scripts["lint:python"])
        self.assertIn("Tools.Architecture.Tests.python_imports", scripts["test:lint"])

    def test_github_events_and_protected_contexts(self):
        self.assertEqual(
            self.github["on"],
            {
                "push": {"branches": ["main"]},
                "pull_request": {"branches": ["main"]},
                "workflow_dispatch": None,
            },
        )
        jobs = self.github["jobs"]
        required = {
            "Lint & Formatting",
            "Tool Tests",
            "Web Checks & Tests",
            "Bumper Bowling",
            "Build & Test (macOS)",
        }
        self.assertLessEqual(required, {job["name"] for job in jobs.values()})
        self.assertEqual(self.github["permissions"], {"contents": "read"})
        self.assertNotIn("secrets.", json.dumps(self.github))
        lint = {
            shlex.join(args): step.get("if")
            for step in jobs["test-web"]["steps"]
            for args in command_lines(step.get("run", ""))
        }
        self.assertIn(("mise exec -- npm run lint", None), lint.items())
        self.assertIn("mise exec -- npm run test:lint", lint)
        lint_tests = lint["mise exec -- npm run test:lint"]
        basic = {"format", "test-web"}
        for event, base, opt_out, expected in (
            ("pull_request", "main", False, set(jobs)),
            ("pull_request", "prior-pr", False, basic),
            ("pull_request", "prior-pr", True, set()),
            ("pull_request", "main", True, set()),
            ("push", "", False, set(jobs)),
            ("workflow_dispatch", "", False, set(jobs)),
        ):
            values = {
                "github.event_name": event,
                "github.event.pull_request.base.ref": base,
                "contains(github.event.pull_request.title, 'NO-CI')": opt_out,
                "always()": True,
            }
            with self.subTest(event=event, base=base, opt_out=opt_out):
                enabled = {
                    key
                    for key, job in jobs.items()
                    if self.condition(job["if"], values)
                }
                self.assertEqual(enabled, expected)
                if enabled:
                    self.assertEqual(
                        self.condition(lint_tests, values), enabled != basic
                    )

    def test_only_new_pr_events_can_supersede_the_current_head(self):
        concurrency = self.github["concurrency"]
        group = concurrency["group"].split("-${{", 1)[1].removesuffix("}}")

        def run(event, ref, number, attempt="1"):
            values = {
                "github.event_name": event,
                "github.ref": ref,
                "github.run_id": number,
                "github.run_attempt": attempt,
            }
            return self.condition(group, values), self.condition(
                concurrency["cancel-in-progress"], values
            )

        self.assertEqual(run("push", "main", 1), (1, False))
        self.assertEqual(run("push", "main", 2), (2, False))
        self.assertEqual(run("workflow_dispatch", "main", 3), (3, False))
        self.assertEqual(run("pull_request", "pr/1", 4), ("pr/1", True))
        self.assertEqual(run("pull_request", "pr/1", 5), ("pr/1", True))
        self.assertEqual(run("pull_request", "pr/1", 4, attempt="2"), (4, False))

    def test_required_tool_result_needs_positive_completion_from_both_jobs(self):
        jobs = self.github["jobs"]
        check = jobs["tool-results"]
        self.assertEqual(check["name"], "Tool Tests")
        self.assertEqual(set(check["needs"]), {"models", "test-tools"})
        self.assertIn("always()", check["if"])
        self.assertIn(
            "./tla-check", [step.get("run") for step in jobs["models"]["steps"]]
        )
        [step] = check["steps"]
        self.assertEqual(
            step["env"],
            {
                "MODELS": "${{ needs.models.result }}",
                "TOOLS": "${{ needs.test-tools.result }}",
            },
        )
        for models, tools in (
            ("success", "success"),
            ("failure", "success"),
            ("cancelled", "success"),
            ("", "success"),
            ("success", "skipped"),
            ("success", "failure"),
        ):
            with self.subTest(models=models, tools=tools):
                result = subprocess.run(
                    ["bash", "-e", "-c", step["run"]],
                    env={"MODELS": models, "TOOLS": tools},
                )
                self.assertEqual(result.returncode == 0, models == tools == "success")

    def test_mr_review_checks_follow_the_api_and_app_independently(self):
        steps = self.github["jobs"]["test-macos"]["steps"]
        (host,) = [
            step for step in steps if step.get("run") == "./test MrReviewHostTests"
        ]
        self.assertEqual(
            host["if"], "hashFiles('Apple/Apps/MrReview/API/Package.swift') != ''"
        )
        (app,) = [step for step in steps if "-scheme MrReview " in step.get("run", "")]
        self.assertEqual(
            app["if"], "hashFiles('Apple/Apps/MrReview/App/Sources/**/*.swift') != ''"
        )
        self.assertIn("variant=Mac Catalyst", app["run"])
        for step in (host, app):
            self.assertFalse(step.get("continue-on-error"))

    def test_full_checks_and_unsigned_preflight(self):
        jobs = self.github["jobs"]
        suite = "Tools/Python/.venv/bin/python -EsB -m Tools.Testing.tool_tests"
        for job, commands in {
            "test-tools": [
                "python3 -B -m Tools.Architecture.direct_imports",
                suite,
                "python3 -B -m Tools.InstallerKit.fastlane_tests",
                "python3 -B -m Tools.InstallerKit.catalog_project test",
                "python3 -m Tools.Testing.run_unittests .circleci/Tests",
                "mise exec -- ./Apple/Apps/Where/RegionKit/regions check",
                'mise exec -- "$venv/bin/python" -B -m Tools.Testing.run_unittests Apple/Apps/Where/RegionKit/Tools/Tests/GIS',
                "./snapshot-shards check",
            ],
            "format": [
                "./sync-agents --check",
                "mise exec -- ruby Tools/InstallerKit/Fastlane/imports.rb",
                "./shellcheck",
                "./swiftformat --lint",
                "mise exec -- ./sf-symbols --lint",
                "./xcstrings --lint",
                "./attribution --check",
            ],
            "architecture": ["bash Tools/Architecture/bumper.sh"],
        }.items():
            self.assertEqual(jobs[job]["runs-on"], "xcode-27")
            actual = [
                args
                for step in jobs[job]["steps"]
                if "if" not in step and not step.get("continue-on-error")
                for args in command_lines(step.get("run", ""))
            ]
            missing = [cmd for cmd in commands if shlex.split(cmd) not in actual]
            self.assertEqual(missing, [], job)
            if job in {"format", "test-tools"}:
                consumer = "./sync-agents --check" if job == "format" else suite
                self.assertLess(
                    actual.index(
                        shlex.split("mise exec -- python -EsB -m Tools.Python.prepare")
                    ),
                    actual.index(shlex.split(consumer)),
                )
                for step in jobs[job]["steps"]:
                    for args in command_lines(step.get("run", "")):
                        self.assertNotIn("./setup", args)
                        if "./sync-agents" in args:
                            self.assertNotIn("--install", args)
        self.assertEqual(jobs["test-macos"]["runs-on"], "xcode-27")
        mac_steps = jobs["test-macos"]["steps"]
        # A second command in the same script can mask a failing suite.
        for name, command in {
            "CreditKit attribution tests": "python3 -B -m Tools.Testing.run_unittests Apple/Shared/CreditKit/Tools/Tests/Host",
            "Where backup upgrade tests": "python3 -B -m Tools.Testing.run_unittests Apple/Apps/Where/Tools/Tests/Host",
            "Periscope macro tests": "python3 -B -m Tools.Apple.macros",
        }.items():
            required = [
                step.get("run", "").strip()
                for step in mac_steps
                if step.get("name") == name
                and "if" not in step
                and not step.get("continue-on-error")
            ]
            self.assertEqual(required, [command], name)
        host = next(
            step for step in mac_steps if step.get("name") == "Periscope macro tests"
        )
        self.assertEqual(
            host["env"]["TEST_WORKDIR"], "${{ github.workspace }}/test-output-host"
        )
        sources = {
            step["with"]["path"]: step["with"]["ref"]
            for step in mac_steps
            if "path" in step.get("with", {})
            and step["uses"].startswith("actions/checkout")
        }
        self.assertEqual(
            sources,
            {
                "installer-source": "${{ github.event.pull_request.head.sha || github.sha }}",
                "installer-controller": "main",
            },
        )
        self.assertIn("Mac Catalyst", json.dumps(mac_steps))
        self.assertNotIn("iOS Simulator", json.dumps(jobs))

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
            s["command"] for s in self.host_scripts("run") if "MrReview" in s["command"]
        ]
        self.assertEqual(len(scripts), 2)
        for api, app in ((False, False), (True, False), (False, True), (True, True)):
            with (
                self.subTest(api=api, app=app),
                tempfile.TemporaryDirectory() as folder,
            ):
                root = Path(folder)
                for command in ("mise", "test", "xcode"):
                    tool = root / command
                    tool.write_text(f'#!/bin/sh\necho {command} "$@"\n')
                    tool.chmod(0o755)
                expected = []
                if api:
                    package = root / "Apple/Apps/MrReview/API/Package.swift"
                    package.parent.mkdir(parents=True)
                    package.touch()
                    expected.append("test MrReviewHostTests")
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
                output = subprocess.check_output(
                    ["bash", "-eo", "pipefail", "-c", "\n".join(scripts)],
                    cwd=root,
                    env={"PATH": f"{folder}:{os.defpath}"},
                    text=True,
                )
                self.assertEqual(output.splitlines(), expected)

    def test_both_controllers_check_the_same_generated_source_without_fallback(self):
        host = self.circle["jobs"]["test-macos"]
        self.assertEqual(
            host["environment"]["SOURCE_SHA"], "<< pipeline.git.revision >>"
        )
        (generate,) = [
            s["command"]
            for s in self.host_scripts("run")
            if "git worktree add" in s["command"]
        ]
        self.assertEqual(generate.strip().splitlines()[-1], "./xcode --no-open")
        for line in (
            'git worktree add --detach "$HOME/installer-source" "$SOURCE_SHA"',
            'git worktree add --detach "$HOME/installer-controller" refs/remotes/origin/main',
            'cd "$HOME/installer-source"',
        ):
            self.assertIn(line, generate.splitlines())
        checks = {s["result"]: s["command"] for s in self.host_scripts("check")}
        deployed = checks["deployed-controller"]
        proposed = checks["proposed-controller"]

        # Exercise the actual rollout scripts. Only an old deployed checkout
        # may run Ruby. A broken or missing candidate must always fail.
        with tempfile.TemporaryDirectory(prefix="controller checks ") as directory:
            root = Path(directory).resolve()
            source = root / "installer-source"
            main = root / "installer-controller"
            # Capture the legacy command without requiring Ruby in this suite.
            mise = root / "mise"
            mise.write_text(
                '#!/bin/sh\nif [ "$1" = trust ]; then exit 0; fi\nprintf "%s\\n" "$PWD" "$@"\n'
            )
            mise.chmod(0o755)
            python = Path("Tools/InstallerKit/signing_project.py")
            ruby = Path("Tools/InstallerKit/signing_preflight.rb")
            for checkout in (source, main):
                (checkout / ruby).parent.mkdir(parents=True)
                (checkout / ruby).touch()

            def run(step, *expected, success=True):
                result = subprocess.run(
                    ["bash", "-eo", "pipefail", "-c", step],
                    cwd=root,
                    env={
                        "HOME": str(root),
                        "PATH": f"{root}:{os.defpath}",
                    },
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(result.returncode == 0, success, result.stderr)
                self.assertEqual(result.stdout.splitlines(), list(expected))

            run(deployed, str(main), "exec", "--", "ruby", str(ruby), ".", str(source))
            run(proposed, success=False)
            for checkout in (main, source):
                (checkout / python).write_text(
                    "import os, sys\nprint(os.getcwd(), *sys.argv[1:], sep='\\n')\n"
                )
            run(deployed, str(main), "check", "--source", str(source))
            run(proposed, str(source), "check", "--source", str(source))
            (main / python).write_text("raise ImportError('broken main')\n")
            run(deployed, success=False)
            (source / python).write_text("raise SystemExit(1)\n")
            run(proposed, success=False)

    def test_full_validation(self):
        # CircleCI can resolve its configuration separately from the checkout.
        # Accept different revisions with the same workflow. Never execute a
        # script from an unverified configuration revision in the fixtures.
        revision = os.environ.get("VALIDATION_CONFIG_SHA")
        if revision is not None or os.environ.get("CIRCLECI") == "true":
            self.assertRegex(revision or "", r"^[0-9a-f]{40}$")
            configured = subprocess.check_output(
                [
                    "git",
                    "--no-replace-objects",
                    "show",
                    f"{revision}:.circleci/config.yml",
                ],
                cwd=self.root,
                text=True,
            )
            self.assertEqual(
                parse_workflow(configured),
                self.circle,
                "CircleCI compiled different workflows. Update this branch and run again.",
            )
        config = self.circle
        jobs = config["jobs"]
        full = config["workflows"]["PR validation"]["jobs"]
        labels = {
            name: f"{name} (<< pipeline.event.name >>)" for name in validation.JOBS
        }
        dependencies = {}
        for item in full:
            ((name, options),) = item.items()
            self.assertNotIn(name, dependencies)
            self.assertTrue(set(options) <= {"name", "requires"}, name)
            self.assertEqual(options["name"], labels[name])
            dependencies[name] = options.get("requires", [])
        self.assertEqual(set(dependencies), validation.JOBS)
        self.assertCountEqual(
            dependencies[validation.VERIFIER],
            [label for role, label in labels.items() if role != validation.VERIFIER],
        )
        for worker in ("test-ios", "snapshot"):
            self.assertEqual(dependencies[worker], [labels["build-ios-tests"]])
            self.assertIn("publish_results", json.dumps(jobs[worker]))
        self.assertEqual(
            jobs[validation.VERIFIER]["environment"]["VALIDATION_EVENT"],
            "<< pipeline.event.name >>",
        )
        for name in ("test-tools", validation.VERIFIER):
            self.assertEqual(
                jobs[name]["environment"]["VALIDATION_CONFIG_SHA"],
                "<< pipeline.config.sha >>",
            )

        for name in ("check", "check_swift_inputs", "run_with_timeout"):
            run = config["commands"][name]["steps"][0]["run"]
            self.assertNotIn("when", run, name)
            self.assertNotIn("background", run, name)
        # An early step halt ends a CircleCI job successfully. The verifier
        # has only its verified checkout, the workspace and the actual check.
        checkout, attach, final = jobs[validation.VERIFIER]["steps"]
        self.assertEqual(checkout, "checkout_without_lfs")
        self.assertEqual(attach, {"attach_workspace": {"at": "ci-test-build"}})
        self.assertIn("run", final)
        host = jobs["test-macos"]["executor"]
        self.assertIn("pipefail", config["executors"][host]["shell"].split())
        self.assertIn("check_swift_inputs", jobs["build-ios-tests"]["steps"])
        self.assertEqual(
            [
                s["run"]["command"].splitlines()
                for s in config["commands"]["check_swift_inputs"]["steps"]
            ],
            [
                [
                    "python3 -m Tools.Architecture.swift_layout_lint",
                    "mise exec -- tuist inspect dependencies --only implicit",
                ]
            ],
        )

        # Match entire steps. Looking for individual lines accepts unreachable
        # commands inside a successful shell condition.
        for name, required in {
            "lint-mac": ["python3 -B -m Tools.CI.mac_lint"],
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
            ],
            "test-web": [
                'python3 -m Tools.CI.web_worker --started "$WEB_STARTED" --output ci-web-results'
            ],
            validation.VERIFIER: [
                "timeout 90s python3 .circleci/verify_coverage.py full"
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
            event, branch="main", *, config=None, target="", title="", flag=""
        ):
            values = {
                "pipeline.event.name": event,
                "pipeline.git.branch": branch,
                "pipeline.config.ref": f"refs/heads/{config or branch}",
                "pipeline.event.github.pull_request.base.ref": target,
                **{
                    f"pipeline.parameters.{key}": "true" if flag == key else "false"
                    for key in circle["parameters"]
                },
            }
            actual = []
            for name, workflow in workflows.items():
                guard = re.sub(
                    r"pipeline\.event\.github\.pull_request\.title matches /([^/]+)/",
                    lambda match: repr(bool(re.fullmatch(match[1], title))),
                    workflow["when"],
                )
                if self.condition(guard, values):
                    actual.append(name)
            return actual

        self.assertEqual(
            triggered(
                "pull_request", "codex/normalize-app-and-test-layout", target="main"
            ),
            ["iOS CI", "PR validation"],
        )
        self.assertEqual(triggered("pull_request", "topic", target="main"), ["iOS CI"])
        self.assertEqual(triggered("pull_request", "topic", target="parent"), [])
        self.assertEqual(
            triggered("pull_request", "topic", target="main", title="draft [no-CI]"), []
        )
        self.assertEqual(
            triggered(
                "pull_request",
                "codex/normalize-app-and-test-layout",
                target="main",
                title="draft [nO-Ci]",
            ),
            [],
        )
        self.assertEqual(triggered("push"), ["iOS CI"])
        self.assertEqual(triggered("push", "topic"), [])
        self.assertEqual(
            triggered("api", "topic", flag="manual_full_gate"),
            ["iOS CI"],
        )
        self.assertEqual(triggered("schedule"), ["Daily Where Audiences"])
        self.assertEqual(triggered("schedule", "topic", config="main"), [])
        self.assertEqual(triggered("schedule", config="topic"), [])

        for flag, name in (
            ("installer_archive", "Installer Archive"),
            ("flyover_export", "Flyover Export"),
        ):
            with self.subTest(workflow=name):
                self.assertEqual(triggered("api", flag=flag), [name])
                self.assertEqual(
                    triggered("api", "topic", config="main", flag=flag), []
                )
                self.assertEqual(triggered("api", config="topic", flag=flag), [])
                self.assertEqual(triggered("push", flag=flag), ["iOS CI"])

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

    def test_one_required_workflow_covers_web_and_all_native_workers(self):
        workflow = self.circle["workflows"]["iOS CI"]
        jobs = self.circle["jobs"]
        entries = {
            name: config for entry in workflow["jobs"] for name, config in entry.items()
        }
        self.assertEqual(
            set(entries),
            {"build-ios-tests", "test-ios", "snapshot", "test-web", "verify-coverage"},
        )
        self.assertFalse(
            any("context" in step or "filters" in step for step in entries.values())
        )
        for worker in ("test-ios", "snapshot"):
            self.assertEqual(
                entries[worker]["requires"], [entries["build-ios-tests"]["name"]]
            )
            self.assertIn("publish_results", json.dumps(jobs[worker]))
        self.assertEqual(
            set(entries["verify-coverage"]["requires"]),
            {entries[worker]["name"] for worker in ("test-ios", "snapshot")},
        )
        self.assert_circle_command(
            "build-ios-tests", "./test", "--everything", "--build-artifacts"
        )
        self.assert_circle_command("test-ios", "./test", "--all")
        self.assert_circle_command("test-ios", "./snapshot-shards compare-enumeration")
        self.assert_circle_command(
            "verify-coverage", "python3 .circleci/verify_coverage.py verify"
        )
        self.assertEqual(
            jobs["snapshot"]["parallelism"],
            len(
                json.loads((self.root / ".circleci/snapshot-shards.json").read_text())[
                    "shards"
                ]
            )
            + 1,
        )
        self.assert_circle_command("snapshot", "./test", "--snapshots", "--only-file")
        self.assert_circle_command("test-web", "python3 -m Tools.CI.web_worker")
        self.assertEqual(jobs["build-where-audiences"]["parallelism"], 2)
        for name in ("build-ios-tests", "build-where-audiences"):
            self.assertIn(
                "ruby", jobs[name]["environment"]["MISE_DISABLE_TOOLS"].split(",")
            )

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
        steps = self.circle["commands"]["prepare_builder"]["steps"]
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
            base = git("rev-parse", "HEAD")
            git("branch", "main", base)
            checker.write_text("pass\n")
            git("commit", "-qam", "topic")
            head = git("rev-parse", "HEAD")
            merge = git(
                "commit-tree", "HEAD^{tree}", "-p", base, "-p", head, "-m", "PR"
            )
            git("update-ref", "refs/pull/7/merge", merge)
            for event, target, proposed, revision, expected in (
                ("pull_request", base, head, head, merge),
                ("upper", base, head, head, None),
                ("pull_request", head, head, head, None),
                ("pull_request", base, base, base, None),
                ("pull_request", base, head, base, None),
                ("push", "", "", base, base),
                ("api", "", "", base, base),
                ("api", "", "", head, None),
            ):
                with self.subTest(
                    event=event, target=target, proposed=proposed, revision=revision
                ):
                    work = tempfile.mkdtemp(dir=root)
                    env = dict(
                        os.environ,
                        REPOSITORY_URL=str(source),
                        CI_EVENT="pull_request" if event == "upper" else event,
                        CI_CONFIG_SHA=base,
                        CI_MANUAL="true" if event == "api" else "false",
                        CI_BASE_REF="parent" if event == "upper" else "main",
                        CI_BASE_SHA=target,
                        CI_HEAD_SHA=proposed,
                        CI_CHECKOUT_SHA=revision,
                        CI_PR_NUMBER="7",
                    )
                    result = subprocess.run(
                        ["bash", "-c", step["command"]],
                        cwd=work,
                        env=env,
                        capture_output=True,
                    )
                    self.assertEqual(
                        result.returncode == 0, bool(expected), result.stderr
                    )
                    if event == "upper":
                        self.assertIn(b"rejected by main", result.stderr)
                        self.assertFalse((Path(work) / ".circleci").exists())
                    if expected:
                        self.assertEqual(
                            subprocess.check_output(
                                ["git", "rev-parse", "HEAD"], cwd=work, text=True
                            ).strip(),
                            expected,
                        )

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
        setup = next(
            step["prepare_builder"]
            for step in worker["steps"]
            if "prepare_builder" in step
        )
        self.assertFalse(setup["require_site_dependencies"])
        self.assert_circle_command(
            "export-flyover", "python3 -m Tools.Flyover.flyover_ci", "--artifacts"
        )
        self.assertEqual(
            archive["archive-app"]["context"], "where-distribution-signing"
        )
