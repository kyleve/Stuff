"""Guard required checks and the boundary before expensive runner allocation."""

import ast
from contextlib import redirect_stderr, redirect_stdout
from io import StringIO
import json
import itertools
import os
import re
from pathlib import Path
import tempfile
import subprocess
import sys
import unittest

from Tools.CI.Sources import ci_observation, web_evidence
from Tools.CI.Sources.ci_changes import Decision, path_inputs
from Tools.CI.Sources.ci_decision import record_classification
from Tools.repository import repository_root, test_group
from Tools.Tests.Support.git_repository import GitRepository
from Tools.Tests.Support.model_fixture import write_model
from Tools.Tests.Support.xcode_command import XcodeCommandFixture


class CIWorkflowTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        root = repository_root(__file__)
        cls.validation_jobs = json.loads(
            (root / "Tools/CI/ci-validation-jobs.json").read_text()
        )
        cls.web_lock = json.loads((root / "package-lock.json").read_text())
        cls.github, cls.setup, cls.continued, cls.distribution = json.loads(
            subprocess.check_output(
                [
                    "ruby",
                    "-ryaml",
                    "-rjson",
                    "-e",
                    "puts JSON.generate(ARGV.map { |path| YAML.load_file(path) })",
                    str(root / ".github/workflows/ci.yml"),
                    str(root / ".circleci/config.yml"),
                    str(root / ".circleci/continue.yml"),
                    str(root / ".github/workflows/installer-distribute-app.yml"),
                ],
                text=True,
            )
        )
        cls.github_workers = cls.github["jobs"].keys() - {
            "changes",
            *cls.validation_jobs["github_actions"]["nightly_jobs"],
        }
        cls.native_workflow = cls.continued["workflows"][
            cls.validation_jobs["circleci"]["workflow"]
        ]

    def test_github_keeps_workflow_triggers(self):
        triggers = self.github.get("on", self.github.get("true"))
        self.assertEqual(
            set(triggers), {"push", "pull_request", "workflow_dispatch", "schedule"}
        )
        self.assertEqual(triggers["schedule"], [{"cron": "17 7 * * *"}])
        concurrency = self.github["concurrency"]
        self.assertIn(
            "github.event_name == 'schedule' && 'nightly' || github.ref",
            concurrency["group"],
        )
        self.assertEqual(
            concurrency["cancel-in-progress"], "${{ github.event_name != 'schedule' }}"
        )
        self.assertEqual(triggers["pull_request"], {"branches": ["main"]})
        self.assertEqual(triggers["push"], {"branches": ["main"]})

    def test_ci_web_install_excludes_the_backlog_cli(self):
        self.assertFalse(
            any(
                f"/{path}".endswith("/node_modules/@schpet/linear-cli")
                for path in self.web_lock["packages"]
            )
        )

    def test_manifest_matches_github_classifier_and_all_workers(self):
        jobs = self.github["jobs"]
        expected = self.validation_jobs["github_actions"]
        self.assertEqual(jobs["changes"]["name"], expected["classifier"])
        self.assertEqual(len({job["name"] for job in jobs.values()}), len(jobs))
        self.assertEqual(
            sorted(jobs[key]["name"] for key in self.github_workers),
            sorted(expected["workers"]),
        )
        self.assertEqual(
            {key: jobs[key]["name"] for key in self.github_workers},
            expected["job_names"],
        )
        # The web gate verifies its assignment and results on CircleCI.
        for worker in self.github_workers - {"test-web"}:
            job = jobs[worker]
            gates = [
                step
                for step in job["steps"]
                if "Tools.CI.Sources.ci_observation verify" in step.get("run", "")
            ]
            self.assertEqual(len(gates), 1)
            gate = gates[0]
            self.assertEqual(
                expected["steps"][gate["name"]],
                {"job": job["name"], "flag": expected["workers"][job["name"]]},
            )
            self.assertEqual(gate["if"], "${{ !cancelled() }}")
            self.assertNotIn("continue-on-error", gate)
            self.assertEqual(
                gate["env"]["CI_SELECTION"], "${{ toJSON(needs.changes) }}"
            )
        for key, name in expected["nightly_jobs"].items():
            self.assertEqual(jobs[key]["name"], name)

    def test_github_native_commands_only_execute_host_suites_and_catalyst(self):
        # Keep the list of execution entry points small. The installer can query
        # iOS build settings, and the nightly controller requests CircleCI work.
        commands = [
            (job, command.strip())
            for job, config in self.github["jobs"].items()
            for step in config["steps"]
            for command in step.get("run", "").replace("\\\n", "").splitlines()
            if re.search(
                r"\./(?:test|simulator)\b|\b(?:xcodebuild|simctl|tuist (?:build|test))\b",
                command,
            )
        ]
        self.assertEqual(
            commands[:3],
            [
                ("architecture", "./test --architecture-only"),
                ("architecture", "./test --architecture-only --skip-rule-tests"),
                ("test-macos", "./test --skip-architecture PeriscopeMacrosTests"),
            ],
        )
        self.assertEqual(len(commands), 4)
        job, catalyst = commands[3]
        self.assertEqual(job, "test-macos")
        self.assertEqual(
            " ".join(catalyst.split()),
            "mise exec -- tuist xcodebuild build -workspace StuffApps.xcworkspace "
            "-scheme MrReview -destination 'generic/platform=macOS,variant=Mac Catalyst' CODE_SIGNING_ALLOWED=NO",
        )

    def test_host_success_cannot_hide_a_missing_failed_or_stale_child(self):
        with tempfile.TemporaryDirectory(prefix="observed wrapper ü ") as directory:
            fixture = XcodeCommandFixture(directory)
            outputs = Decision("native", "").outputs() | {"verified": "success"}
            env = {
                "RUNNER_TEMP": directory,
                "GITHUB_JOB": "test-macos",
                "GITHUB_SHA": "fixture-commit",
                "GITHUB_RUN_ID": "123",
                "GITHUB_RUN_ATTEMPT": "2",
                "GITHUB_REPOSITORY": "owner/Stuff",
                "CI_OBSERVE_SUITES": "true",
                "CI_SELECTION": json.dumps({"outputs": outputs, "result": "success"}),
            }
            wrapper = fixture.run(
                "test", "--skip-architecture", "PeriscopeMacrosTests", **env
            )
            self.assertEqual(wrapper.returncode, 0, wrapper.stderr)
            gate = next(
                step
                for step in self.github["jobs"]["test-macos"]["steps"]
                if step.get("name") == "Verify host suites and ownership"
            )
            self.assertEqual(
                gate["env"]["OWNERSHIP_RESULT"], "${{ steps.ownership.outcome }}"
            )

            def check(ownership="success"):
                return subprocess.run(
                    ["bash", "-e", "-c", gate["run"]],
                    env=fixture.environment({**env, "OWNERSHIP_RESULT": ownership}),
                    cwd=fixture.root,
                    text=True,
                    capture_output=True,
                )

            self.assertEqual(check().returncode, 0)
            self.assertNotEqual(check("failure").returncode, 0)
            results = ci_observation.results_path(env)
            suite = "PeriscopeMacrosTests"
            rows = results.read_text().splitlines(keepends=True)
            results.write_text(
                "".join(row for row in rows if json.loads(row)["suite"] != suite)
            )
            missing = check()
            self.assertNotEqual(missing.returncode, 0)
            self.assertIn(f"unverified: {suite}", missing.stderr)
            results.write_text("".join(rows))
            ci_observation.record(suite, "success", env)
            duplicate = check()
            self.assertNotEqual(duplicate.returncode, 0)
            self.assertIn(f"unexpected invocation: {suite}", duplicate.stderr)
            self.assertIn(f"2 invocation(s) of {suite}", duplicate.stdout)
            ci_observation.record(suite, "failure", env)
            failed = check()
            self.assertNotEqual(failed.returncode, 0)
            self.assertIn(f"failure: {suite}", failed.stderr)
            env["GITHUB_RUN_ATTEMPT"] = "3"
            stale = check()
            self.assertNotEqual(stale.returncode, 0)
            self.assertIn("stale result", stale.stderr)

    def test_hosted_discovery_rejects_incomplete_identity_before_execution(self):
        env = dict.fromkeys(
            (
                "RUNNER_TEMP",
                "GITHUB_REPOSITORY",
                "GITHUB_SHA",
                "GITHUB_RUN_ID",
                "GITHUB_RUN_ATTEMPT",
                "GITHUB_JOB",
            ),
            "provided",
        )
        for key in env:
            with self.subTest(key=key), self.assertRaisesRegex(ValueError, "identity"):
                ci_observation.main(["tools", "python"], {**env, key: ""})

    def test_github_host_no_longer_installs_or_runs_flyover(self):
        job = self.github["jobs"]["test-macos"]
        self.assertNotIn("npm", json.dumps(job))
        self.assertNotIn("flyover", json.dumps(job).lower())
        step = next(
            s for s in job["steps"] if s.get("name") == "Host-side regression tests"
        )
        self.assertEqual(step["env"]["CI_OBSERVE_SUITES"], "true")
        assignments = ci_observation.expected(
            repository_root(__file__), Decision("native", "").outputs()
        )
        self.assertNotIn("Web Checks & Tests", assignments)
        self.assertTrue(
            set(ci_observation.FLYOVER).isdisjoint(assignments[job["name"]])
        )

    def test_classification_diagnostics_precede_model_work_and_never_supply_proof(self):
        steps = self.github["jobs"]["changes"]["steps"]
        upload = next(
            step
            for step in steps
            if step.get("name") == "Preserve classification diagnostics"
        )
        self.assertLess(
            steps.index(upload),
            next(i for i, step in enumerate(steps) if step.get("id") == "tla"),
        )
        self.assertEqual(upload["if"], "${{ always() }}")
        self.assertTrue(upload["continue-on-error"])
        self.assertEqual(upload["with"]["path"], steps[1]["env"]["CI_DECISION_PATH"])
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "classification.json"
            env = {
                "CI_DECISION_PATH": str(path),
                "CI_PR_NUMBER": "77",
                "CI_BASE_SHA": "a" * 40,
                "CI_HEAD_SHA": "b" * 40,
                "GITHUB_SHA": "c" * 40,
                "GITHUB_REPOSITORY": "owner/Stuff",
                "GITHUB_RUN_ID": "10",
                "GITHUB_RUN_ATTEMPT": "2",
                "GITHUB_JOB": "changes",
                "GH_TOKEN": "secret",
            }
            record_classification(
                Decision(
                    "full",
                    "arbitrary exception with secret",
                    violation=True,
                    examples=(
                        "../escape",
                        "/tmp/file",
                        "A\nB/.ciconfig",
                        *("x" * 400 for _ in range(8)),
                    ),
                ),
                env,
            )
            raw = path.read_text()
            self.assertNotIn("secret", raw)
            self.assertEqual(len(raw.splitlines()), 1)
            record = json.loads(raw)
            self.assertEqual(record["reason"], "invalid_policy")
            self.assertEqual(record["checkout"], env["GITHUB_SHA"])
            self.assertEqual(record["head"], env["CI_HEAD_SHA"])
            self.assertEqual(record["attempt"], "2")
            self.assertEqual(record["examples"], ["A\nB/.ciconfig"] + ["x" * 240] * 4)
            record_classification(None, env)
            self.assertEqual(
                json.loads(path.read_text())["reason"], "unavailable_evidence"
            )

    def test_mac_uploads_both_records_even_on_failure_before_host_tests(self):
        steps = self.github["jobs"]["test-macos"]["steps"]
        self.assertEqual(steps[0]["with"]["fetch-depth"], 0)
        preview = next(step for step in steps if step.get("id") == "ownership")
        self.assertTrue(preview["continue-on-error"])
        self.assertEqual(
            preview["env"]["CI_PR_NUMBER"], "${{ github.event.pull_request.number }}"
        )
        directory = preview["env"]["CI_OWNERSHIP_DIR"]
        self.assertTrue(directory.startswith("${{ runner.temp }}/"))
        upload = steps[steps.index(preview) + 1]
        self.assertEqual(upload["uses"], "actions/upload-artifact@v4")
        self.assertEqual(upload["if"], "${{ always() }}")
        self.assertTrue(upload["continue-on-error"])
        self.assertEqual(upload["with"]["name"], "ownership-${{ github.run_attempt }}")
        self.assertEqual(
            upload["with"]["path"].splitlines(),
            [f"{directory}/preview.json", f"{directory}/inventory.json"],
        )

    def test_read_error_during_mac_consumer_check_requires_inventory(self):
        from unittest.mock import patch
        from Tools.CI.Sources import ci_actions_ownership as ownership

        with (
            patch.object(ownership.subprocess, "run") as command,
            patch.object(ownership, "assess", return_value=ownership.Comparison(False)),
            patch.object(ownership, "missing_consumers", side_effect=ValueError),
            redirect_stderr(StringIO()) as errors,
            redirect_stdout(StringIO()) as output,
        ):
            command.return_value.stdout = '{"explanation":{}}'
            self.assertIsNone(ownership.check(None, {}, ["--dry-run"]))
        self.assertIn("Cannot read --dry-run result", errors.getvalue())
        self.assertIn("--dry-run: unavailable_evidence", output.getvalue())

    def test_mac_rejects_a_missing_site_or_tool_consumer(self):
        from unittest.mock import patch
        from Tools.CI.Sources.ci_actions_ownership import missing_consumers

        env = dict(
            CI_BASE_SHA="base",
            CI_HEAD_SHA="head",
            GITHUB_SHA="merge",
            CI_SELECTION=json.dumps(
                {"outputs": {"selection": "native", "tool_groups": "Reports"}}
            ),
        )
        info = dict(
            tools={"required": ["Reports", "Testing"]},
            web={"chains": {"artifact": {"reader": ["artifact"]}}},
        )
        with patch(
            "Tools.CI.Sources.ci_routing.web_plan", return_value={"sites": []}
        ) as plan:
            self.assertEqual(
                missing_consumers(None, env, info),
                ["Missing tool group: Testing", "Missing web workspace: reader"],
            )
            plan.assert_called_once_with(
                None, base="base", revision="head", checkout="merge", selection="native"
            )
            plan.return_value = {"sites": ["reader"]}
            info["tools"]["required"].remove("Testing")
            self.assertEqual(missing_consumers(None, env, info), [])

    def test_mac_compares_actual_merge_and_retains_policy_failure_through_full_audit(
        self,
    ):
        step = next(
            step
            for step in self.github["jobs"]["test-macos"]["steps"]
            if step.get("id") == "ownership"
        )
        with tempfile.TemporaryDirectory() as directory:
            repo = GitRepository(directory)
            repo.write(
                "Tools/CI/Sources/ci_actions_ownership.py",
                (
                    repository_root(__file__)
                    / "Tools/CI/Sources/ci_actions_ownership.py"
                ).read_text(),
            )
            repo.write(
                "test",
                """#!/bin/bash
echo "$@" >> calls
if [[ "$1" = --dry-run ]]; then
    case "$RESULT" in
      unavailable-objects*)
        echo '{"mode":"full","explanation":{"version":1,"violation":false,"warnings":["Suite comparison unavailable (CalledProcessError)"],"reason":"unavailable"}}'
        exit 0 ;;
      unavailable-conflict)
        echo '{"mode":"full","explanation":{"version":1,"violation":false,"warnings":[],"reason":"full","effective":[],"proposed":[{"suite":"ToolsSnapshotTests"}]}}'
        exit 0 ;;
      unavailable*) exit 2 ;;
      omission|empty)
        chains='{}'
        if [[ "$RESULT" = omission ]]; then
            chains='{"ToolsSnapshotTests":["site","HTML"]}'
        fi
        echo '{"mode":"empty","selected":[],"unit_bundles":[],"snapshot_bundles":["ToolsSnapshotTests"],"changed_paths":["site"],"explanation":{"version":1,"violation":false,"paths":{"site":{"chains":'"$chains"'}},"baseline":"full","proposed":[],"effective":[],"warnings":[],"reason":"empty"}}'
        exit 0 ;;
    esac
    echo '{"explanation":{"version":1,"violation":true,"errors":["missing ToolsSnapshotTests"]}}'
elif [[ "$RESULT" = unavailable-both ]]; then
    echo 'not JSON'
elif [[ "$RESULT" = unavailable-invalid || "$RESULT" = unavailable-objects-invalid ]]; then
    echo '{"version":1,"violation":true,"errors":["missing ToolsSnapshotTests"]}'
else
    echo '{"version":1,"violation":false,"gaps":["unknown.py"],"warnings":[],"reason":"inventory"}'
fi
""",
            )
            (repo.root / "test").chmod(0o755)
            head = repo.commit()
            repo.git("switch", "main")
            repo.git("merge", "--no-ff", "--no-edit", "topic")
            checkout = repo.git("rev-parse", "HEAD")
            identity = {
                "version": 1,
                "provider": "github",
                "repository": "owner/Stuff",
                "run": "10",
                "attempt": "2",
                "job": "test-macos",
                "pr": "77",
                "checkout": checkout,
                "policy_revision": checkout,
                "head": head,
                "base": repo.base,
            }

            def compare(outcome, selection, output):
                calls = repo.root / "calls"
                calls.write_text("")
                result = subprocess.run(
                    ["bash", "-e", "-c", step["run"]],
                    cwd=repo.root,
                    capture_output=True,
                    text=True,
                    env={
                        "PATH": os.environ["PATH"],
                        "GITHUB_SHA": checkout,
                        "CI_HEAD_SHA": head,
                        "CI_BASE_SHA": repo.base,
                        "GITHUB_REPOSITORY": "owner/Stuff",
                        "GITHUB_RUN_ID": "10",
                        "GITHUB_RUN_ATTEMPT": "2",
                        "GITHUB_JOB": "test-macos",
                        "CI_PR_NUMBER": "77",
                        "CI_OWNERSHIP_DIR": str(output),
                        "RESULT": outcome,
                        "CI_SELECTION": json.dumps(
                            {
                                "result": "success",
                                "outputs": {
                                    "selection": selection,
                                    "verified": "success",
                                },
                            }
                        ),
                    },
                )
                expected = [f"--dry-run --json --base {repo.base} --head {checkout}"]
                if selection == "full" or outcome.startswith("unavailable"):
                    expected.append("--audit-ownership --json")
                self.assertEqual(calls.read_text().splitlines(), expected)
                return result

            missing = "unavailable_evidence"
            for outcome, selection, status, preview, audit in (
                ("violation", "full", 1, "invalid_policy", "inventory"),
                ("omission", "full", 1, "unsafe_omission", "inventory"),
                ("unavailable", "native", 0, missing, "inventory"),
                ("unavailable-objects", "native", 0, missing, "inventory"),
                ("unavailable-conflict", "native", 0, missing, "inventory"),
                ("unavailable-objects-invalid", "native", 1, missing, "invalid_policy"),
                ("unavailable-invalid", "native", 1, missing, "invalid_policy"),
                ("unavailable-both", "native", 1, missing, missing),
                ("empty", "native", 0, "empty", None),
            ):
                output = repo.root / outcome
                result = compare(outcome, selection, output)
                self.assertEqual(result.returncode, status, result.stderr)
                if status and audit != missing:
                    self.assertIn("ToolsSnapshotTests", result.stderr)
                for stage, reason in (("preview", preview), ("inventory", audit)):
                    path = output / f"{stage}.json"
                    if reason is None:
                        self.assertFalse(path.exists())
                        continue
                    record = json.loads(path.read_text())
                    self.assertEqual(record.pop("stage"), stage)
                    self.assertEqual(record.pop("reason"), reason)
                    scope = "empty" if reason == "empty" else "full"
                    self.assertEqual(record.pop("requested_scope"), scope)
                    examples = record.pop("examples")
                    if reason in {"empty", "unsafe_omission"}:
                        self.assertEqual(examples, ["site"])
                    if reason == "inventory":
                        self.assertEqual(examples, ["unknown.py"])
                    self.assertEqual(record, identity)

            # A file in place of the destination directory prevents writes.
            for outcome, status in (("empty", 0), ("omission", 1)):
                result = compare(outcome, "native", repo.root / "test")
                self.assertEqual(result.returncode, status, result.stderr)
                self.assertIn("Could not save CI decision diagnostics", result.stderr)

    def test_manifest_matches_all_native_validation_jobs(self):
        jobs = [
            (key, options["name"])
            for item in self.native_workflow["jobs"]
            for key, options in item.items()
        ]
        self.assertEqual(len({name for _, name in jobs}), len(jobs))
        focused = {
            "validation-skipped": "skipped_job",
            "mr-review-ios": "mr_review_job",
        }
        for job, field in focused.items():
            self.assertEqual(
                [name for key, name in jobs if key == job],
                [self.validation_jobs["circleci"][field]],
            )
        full_names = [name for key, name in jobs if key not in focused]
        self.assertEqual(
            sorted(full_names), sorted(self.validation_jobs["circleci"]["jobs"])
        )

    def test_snapshot_inventory_runs_once_after_exporting_unit_results(self):
        jobs = self.continued["jobs"]
        owners = [
            (job, index)
            for job, config in jobs.items()
            for index, step in enumerate(config["steps"])
            if isinstance(step, dict)
            and isinstance(step.get("run"), dict)
            and step["run"].get("command")
            == "bash .circleci/validate_snapshot_inventory.sh"
        ]
        self.assertEqual([job for job, _ in owners], ["test-ios"])
        steps = jobs["test-ios"]["steps"]
        _, gate = owners[0]
        self.assertTrue(any("export_test_results" in step for step in steps[:gate]))
        self.assertTrue(
            any("collect_diagnostics" in step for step in steps[gate + 1 :])
        )

    def test_every_github_worker_uses_the_same_fail_safe_selection(self):
        jobs = self.github["jobs"]
        for key, job in jobs.items():
            if key not in self.github_workers:
                continue
            with self.subTest(job=key):
                self.assertEqual(
                    job["needs"],
                    ["changes", "nightly-native"] if key == "test-web" else "changes",
                )
                self.assertIn("!cancelled()", job["if"])
                self.assertIn("needs.changes.result != 'success'", job["if"])
                flag = self.validation_jobs["github_actions"]["workers"][job["name"]]
                if key == "test-web":
                    self.assertIn("github.event_name != 'schedule'", job["if"])
                    flag = "run_native"
                self.assertIn(f"needs.changes.outputs.{flag} != 'false'", job["if"])
                self.assertIn(
                    "!contains(github.event.pull_request.title, 'NO-CI')", job["if"]
                )
        classifier = jobs["changes"]
        self.assertEqual(classifier["runs-on"], "ubuntu-latest")
        self.assertEqual(classifier["steps"][0]["with"]["fetch-depth"], 0)
        command = classifier["steps"][1]
        self.assertIn("Tools.CI.Sources.ci_changes", command["run"])
        self.assertIn('--checkout "$GITHUB_SHA"', command["run"])
        outputs = classifier["outputs"]
        self.assertEqual(outputs["verified"], "${{ steps.verify.outcome }}")
        for flag in outputs.keys() - {"verified", "upper_pr"}:
            self.assertEqual(
                outputs[flag], "${{ steps.classify.outputs." + flag + " }}"
            )
        self.assertEqual(
            command["env"]["CI_HEAD_SHA"],
            "${{ github.event.pull_request.head.sha || github.sha }}",
        )
        self.assertEqual(
            command["env"]["CI_BASE_SHA"],
            "${{ github.event_name == 'push' && github.event.before || github.event.pull_request.base.sha }}",
        )

    def test_verified_groups_and_pipeline_are_recorded_only_after_success(self):
        jobs = self.github["jobs"]
        tools = jobs["test-tools"]
        step = next(
            s for s in tools["steps"] if s.get("name") == "Python and Ruby tool tests"
        )
        self.assertEqual(
            step["run"], "python3 -m Tools.CI.Sources.ci_observation tools"
        )
        self.assertNotIn("if", step)
        self.assertNotIn("continue-on-error", step)
        self.assertEqual(tools["steps"][-2]["name"], "Verify tool suites")
        web = jobs["test-web"]
        for job, name, field in (
            (tools, "Verified tool groups ${{ env.CI_TOOL_GROUPS }}", "CI_TOOL_GROUPS"),
            (
                web,
                "Verified web pipeline ${{ steps.web.outputs.pipeline_id }}",
                "PIPELINE_ID",
            ),
        ):
            marker = job["steps"][-1]
            self.assertEqual(marker["name"], name)
            self.assertNotIn("if", marker)
            self.assertNotIn("continue-on-error", marker)
            for value in ("", "present"):
                result = subprocess.run(
                    ["bash", "-e", "-c", marker["run"]], env={field: value}
                )
                self.assertEqual(result.returncode == 0, bool(value))
        self.assertEqual(
            web["steps"][-1]["env"]["PIPELINE_ID"],
            "${{ steps.web.outputs.pipeline_id }}",
        )

    def test_tool_groups_and_web_scope_require_verified_selection(self):
        jobs = self.github["jobs"]
        groups = jobs["test-tools"]["env"]["CI_TOOL_GROUPS"]
        verifier = next(s for s in jobs["test-web"]["steps"] if s.get("id") == "web")
        for result, verified, present in itertools.product(
            ("success", "failure"), ("success", ""), (True, False)
        ):
            with self.subTest(result=result, verified=verified, present=present):
                values = self.worker_values({}, result=result, verified=verified)
                values["needs.changes.outputs.tool_groups"] = (
                    "CI Reports" if present else ""
                )
                values["needs.changes.outputs.selection"] = "tools" if present else ""
                valid = present and result == verified == "success"
                self.assertEqual(
                    self.condition(groups, values), "CI Reports" if valid else "all"
                )
                self.assertEqual(
                    self.condition(verifier["env"]["CI_SELECTION"], values),
                    "tools" if valid else "full",
                )

    def test_web_verifier_uses_the_event_checkout_and_uploads_attempt_proof(self):
        jobs = self.github["jobs"]
        job = jobs["test-web"]
        self.assertEqual(job["runs-on"], "ubuntu-latest")
        self.assertEqual(job["timeout-minutes"], 45)
        self.assertEqual(
            job["permissions"],
            {"contents": "read", "actions": "read", "statuses": "read"},
        )
        checkout, gate, upload, _ = job["steps"]
        self.assertEqual(
            checkout["with"],
            {
                "ref": "${{ github.sha }}",
                "fetch-depth": 0,
                "persist-credentials": False,
            },
        )
        self.assertEqual(gate["name"], "Verify CircleCI web assignment")
        self.assertEqual(gate["id"], "web")
        self.assertEqual(gate["run"], "python3 -m Tools.CI.Sources.ci_web_verifier")
        for step in (gate, upload):
            self.assertNotIn("if", step)
            self.assertNotIn("continue-on-error", step)
        env = gate["env"]
        for field in ("CI_BASE_SHA", "CI_HEAD_SHA", "CI_PR_NUMBER"):
            self.assertEqual(env[field], jobs["changes"]["steps"][1]["env"][field])
        self.assertEqual(env["GH_TOKEN"], "${{ github.token }}")
        self.assertEqual(upload["name"], "Preserve web verification")
        self.assertEqual(upload["uses"], "actions/upload-artifact@v4")
        self.assertEqual(
            upload["with"],
            {
                "name": "web-verification-${{ github.run_attempt }}",
                "path": env["CI_WEB_VERIFICATION"],
                "if-no-files-found": "error",
            },
        )

    def test_stack_defers_test_jobs_until_the_pr_targets_main(self):
        setup = self.setup["workflows"]["Select workflows"]["when"]
        # The same full selection runs only lint above the bottom of the stack.
        for base, trunk, run_tests in (
            ("main", "", True),
            ("main", "main", True),
            ("foundation", "main", False),
            ("reader", "main", False),
        ):
            with self.subTest(base=base, trunk=trunk):
                github = self.worker_values(
                    Decision("full", "").outputs(), base=base, trunk=trunk
                )
                circle = {
                    "pipeline.event.name": "pull_request",
                    "pipeline.event.github.pull_request.base.ref": base,
                    "pipeline.event.context.stack.base.ref": trunk,
                    "pipeline.event.github.pull_request.title matches /.*NO-CI.*/": False,
                    "pipeline.parameters.manual_full_gate": "false",
                    "pipeline.parameters.flyover_export": "false",
                    "pipeline.parameters.installer_archive": "false",
                    "pipeline.git.branch": "feature",
                    "pipeline.config.ref": "refs/heads/feature",
                }
                self.assertEqual(self.condition(setup, circle), run_tests)
                self.assertEqual(
                    self.selected_workers(github),
                    self.github_workers if run_tests else {"format"},
                )

    def test_stack_preserves_lint_selection_and_requires_both_bases(self):
        docs = self.worker_values(
            Decision("documentation", "").outputs(), base="foundation", trunk="main"
        )
        self.assertEqual(self.selected_workers(docs), set())
        for base, trunk in (("", "main"), ("foundation", ""), ("feature", "release")):
            values = self.worker_values(
                Decision("full", "").outputs(), base=base, trunk=trunk
            )
            self.assertEqual(self.selected_workers(values), self.github_workers)
        values = self.worker_values(Decision("full", "").outputs())
        values["needs.changes.outputs.upper_pr"] = ""
        self.assertEqual(self.selected_workers(values), self.github_workers)

    def test_web_gate_handles_manual_and_nightly_pipelines_and_empty_pr_scope(self):
        triggers = self.github.get("on", self.github.get("true"))
        self.assertTrue(
            triggers["workflow_dispatch"]["inputs"]["circleci_pipeline"]["required"]
        )
        jobs = self.github["jobs"]
        native = jobs["nightly-native"]
        self.assertEqual(native["steps"][-1]["id"], "controller")
        self.assertEqual(
            native["outputs"]["pipeline_id"],
            "${{ steps.controller.outputs.pipeline_id }}",
        )
        job = jobs["test-web"]
        pipeline = job["steps"][1]["env"]["CI_PIPELINE_ID"]
        for event, selection, expected, nightly, manual in (
            ("schedule", "reused", False, "", ""),
            ("schedule", "nightly", True, "nightly", ""),
            ("workflow_dispatch", "full", True, "", "manual"),
            ("pull_request", "documentation", True, "", ""),
            ("push", "reused", True, "", ""),
        ):
            with self.subTest(event=event, selection=selection):
                values = self.worker_values(Decision(selection, "").outputs())
                values["github.event_name"] = event
                self.assertEqual(self.condition(job["if"], values), expected)
                values["needs.nightly-native.outputs.pipeline_id"] = nightly
                values["inputs.circleci_pipeline"] = manual
                self.assertEqual(self.condition(pipeline, values), nightly or manual)

    def test_region_checks_run_independently_in_tool_tests(self):
        jobs = self.github["jobs"]
        steps = {step.get("name"): step for step in jobs["test-tools"]["steps"]}
        for gis, offline in itertools.product(("true", "false"), repeat=2):
            values = self.worker_values(
                {"run_boundary_tests": gis, "run_region_check": offline}
            )
            for name, suite, flag in (
                ("RegionKit boundary converter tests", "region:gis", gis),
                ("RegionKit offline reproduction", "region:offline", offline),
            ):
                step = steps[name]
                self.assertEqual(
                    step["run"],
                    f"python3 -m Tools.CI.Sources.ci_observation run {suite}",
                )
                self.assertNotIn("continue-on-error", step)
                self.assertEqual(self.condition(step["if"], values), flag == "true")

    def test_mac_jobs_require_the_review_runner(self):
        steps = self.github["jobs"]["test-macos"]["steps"]
        commands = [
            s["run"]
            for s in steps
            if s.get("if")
            == "hashFiles('Apple/Apps/MrReview/Tools/test.rb') != '' && steps.review-skip.outcome != 'success'"
        ]
        self.assertIn("mise exec -- ruby Apple/Apps/MrReview/Tools/test.rb", commands)
        self.assertIn("-scheme MrReview", "\n".join(commands))

    def test_installer_preflight_uses_main_controller_and_exact_pr_source(self):
        jobs = self.github["jobs"]
        job = jobs["test-macos"]
        self.assertIn(
            "needs.changes.outputs.run_installer_preflight",
            job["env"]["RUN_INSTALLER_PREFLIGHT"],
        )
        steps = {step.get("name"): step for step in job["steps"]}
        source = steps["Check out installer source"]
        controller = steps["Check out the deployed signing controller"]
        self.assertEqual(
            source["with"]["ref"],
            "${{ github.event.pull_request.head.sha || github.sha }}",
        )
        self.assertEqual(controller["with"]["ref"], "main")
        self.assertFalse(source["with"]["persist-credentials"])
        self.assertFalse(controller["with"]["persist-credentials"])
        generate = steps["Generate the installer source project"]
        self.assertEqual(generate["working-directory"], source["with"]["path"])
        self.assertIn("./ide --no-open", generate["run"])
        verify = steps["Verify the unsigned installer handoff"]
        observe = "python3 -m Tools.CI.Sources.ci_observation run"
        validator = (
            "mise exec -- ruby Tools/InstallerKit/Signing/Sources/signing_preflight.rb"
        )
        deployed = controller["with"]["path"]
        proposed = source["with"]["path"]
        self.assertNotEqual(deployed, proposed)
        self.assertEqual(
            verify["run"].splitlines(),
            [
                f"{observe} installer:deployed {validator} {deployed} {proposed}",
                f"{observe} installer:proposed {validator} {proposed} {proposed}",
            ],
        )
        for step in (source, controller, generate, verify):
            self.assertEqual(step["if"], "env.RUN_INSTALLER_PREFLIGHT == 'true'")

    def test_github_reads_evidence_only_on_main_pushes_schedules_and_same_repo_prs(
        self,
    ):
        classifier = self.github["jobs"]["changes"]
        command = classifier["steps"][1]
        self.assertEqual(
            classifier["permissions"],
            {
                key: "read"
                for key in (
                    "contents",
                    "actions",
                    "pull-requests",
                    "statuses",
                )
            },
        )
        for event, source, expected in (
            ("push", "", "read-token"),
            ("schedule", "", "read-token"),
            ("pull_request", "owner/Stuff", "read-token"),
            ("pull_request", "fork/Stuff", ""),
            ("workflow_dispatch", "", ""),
        ):
            token = self.condition(
                command["env"]["GH_TOKEN"],
                {
                    "github.event_name": event,
                    "github.event.pull_request.head.repo.full_name": source,
                    "github.repository": "owner/Stuff",
                    "github.token": "read-token",
                },
            )
            self.assertEqual(token, expected, (event, source))
        self.assertEqual(
            command["env"]["CI_PR_NUMBER"], "${{ github.event.pull_request.number }}"
        )
        self.assertIn('--pr-number "$CI_PR_NUMBER"', command["run"])
        base = next(
            step
            for step in classifier["steps"]
            if step.get("name") == "PR base ${{ github.event.pull_request.base.sha }}"
        )
        self.assertEqual(base["if"], "github.event_name == 'pull_request'")
        self.assertNotIn("continue-on-error", base)
        checkout = next(
            step
            for step in classifier["steps"]
            if step.get("name") == "PR checkout ${{ github.sha }}"
        )
        self.assertEqual(checkout["if"], "github.event_name == 'pull_request'")
        self.assertNotIn("continue-on-error", checkout)
        with tempfile.TemporaryDirectory() as directory:
            repo = GitRepository(directory)
            for sha, status in ((repo.base, 0), ("0" * 40, 1)):
                result = subprocess.run(
                    ["bash", "-e", "-c", checkout["run"]],
                    cwd=repo.root,
                    env={"PATH": os.environ["PATH"], "GITHUB_SHA": sha},
                )
                self.assertEqual(result.returncode, status)
        self.assertEqual(
            command["env"]["CI_PUSH_FORCED"], "${{ toJSON(github.event.forced) }}"
        )
        self.assertIn('--push-forced "$CI_PUSH_FORCED"', command["run"])
        self.assertIn('--branch "$GITHUB_REF_NAME"', command["run"])
        self.assertIn('--repository "$GITHUB_REPOSITORY"', command["run"])

    def test_circleci_continues_once_and_inherits_original_parameters(self):
        self.assertTrue(self.setup["setup"])
        self.assertNotIn("setup", self.continued)
        self.assertEqual(len(self.setup["workflows"]), 1)
        parameters = dict(self.continued["parameters"])
        self.assertEqual(
            parameters.pop("ownership_result"), {"type": "string", "default": ""}
        )
        self.assertEqual(
            parameters.pop("validation_scope"),
            {
                "type": "enum",
                "enum": ["full", "skip", "mr_review", "candidate"],
                "default": "full",
            },
        )
        self.assertEqual(
            parameters.pop("web_scope"),
            {"type": "enum", "enum": ["run", "skip"], "default": "run"},
        )
        self.assertEqual(parameters, self.setup["parameters"])
        job = self.setup["jobs"]["select-workflows"]
        self.assertIn("docker", job)
        self.assertNotIn("context", job)
        self.assertIn(
            "Tools.CI.Sources.ci_circleci", job["steps"][-3]["run"]["command"]
        )
        self.assertEqual(
            job["steps"][-2]["store_artifacts"],
            {
                "path": "ci-web-assignment.json",
                "destination": "comparison/web-assignment.json",
            },
        )
        self.assertEqual(
            job["steps"][-1]["store_artifacts"]["path"], "ci-setup-decision.json"
        )
        for key, suffix in (
            ("CI_BASE_SHA", "base.sha"),
            ("CI_HEAD_SHA", "head.sha"),
            ("CI_PR_NUMBER", "number"),
        ):
            self.assertEqual(
                job["environment"][key],
                f"<< pipeline.event.github.pull_request.{suffix} >>",
            )

        self.assertEqual(
            job["environment"]["CI_CHECKOUT_SHA"], "<< pipeline.git.revision >>"
        )
        self.assertEqual(job["environment"]["CI_BRANCH"], "<< pipeline.git.branch >>")
        self.assertEqual(
            job["environment"]["CI_REPOSITORY"],
            "<< pipeline.config.repository.name >>",
        )

    def test_guidance_checks_the_pr_checkout_tree_and_runs_again_in_required_lint(self):
        jobs = self.github["jobs"]
        classifier = jobs["changes"]
        checkout = classifier["steps"][0]["with"]
        self.assertNotIn("sparse-checkout", checkout)
        self.assertFalse(checkout["lfs"])
        self.assertEqual(self.github["env"]["MISE_NO_HOOKS"], "1")
        setup = next(
            step
            for step in classifier["steps"]
            if step.get("uses") == "jdx/mise-action@v5"
        )
        self.assertEqual(setup["with"]["install_args"], "ruby")
        classify_step = next(
            step for step in classifier["steps"] if step.get("id") == "classify"
        )
        self.assertIn("git rev-parse 'HEAD^{tree}'", classify_step["run"])
        proof_name = (
            "${{ github.event_name == 'pull_request' && "
            "format('Check agent guidance for PR #{0} on tree {1}', github.event.number, steps.classify.outputs.tree) "
            "|| 'Agent guidance check' }}"
        )
        for job, name in (
            (classifier, proof_name),
            (jobs["format"], "Agent guidance check"),
        ):
            check = next(step for step in job["steps"] if step.get("name") == name)
            self.assertEqual(check["run"], "mise exec ruby -- ./check-agents")
            self.assertNotIn("if", check)
            self.assertNotIn("continue-on-error", check)
            self.assertNotIn("continue-on-error", job)
        self.assertNotIn("skip_validation", classifier["if"])
        self.assertIn("needs.changes.result != 'success'", jobs["format"]["if"])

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

    def worker_values(
        self, decision, *, result="success", verified="success", base="main", trunk=""
    ):
        values = {
            "contains(github.event.pull_request.title, 'NO-CI')": False,
            "cancelled()": False,
            "github.event_name": "pull_request",
            "github.event.pull_request.base.ref": base,
            "github.event.pull_request.stack.base.ref": trunk,
            "needs.changes.result": result,
            "needs.changes.outputs.verified": verified,
        }
        outputs = self.github["jobs"]["changes"]["outputs"]
        values["needs.changes.outputs.upper_pr"] = str(
            self.condition(outputs["upper_pr"], values)
        ).lower()
        # Substitute run_architecture_rules before the shorter run_architecture.
        for name in sorted(outputs, key=len, reverse=True):
            if name.startswith("run_"):
                values[f"needs.changes.outputs.{name}"] = decision.get(name, "")
        return values

    def selected_workers(self, values):
        return {
            key
            for key, job in self.github["jobs"].items()
            if key in self.github_workers and self.condition(job["if"], values)
        }

    def assert_worker_steps_match_evidence(self, workers, decision, values):
        jobs = {job["name"]: (key, job) for key, job in self.github["jobs"].items()}
        # GitRepository includes the Mr Review runner in every checkout.
        values["hashFiles('Apple/Apps/MrReview/Tools/test.rb')"] = "present"
        values["steps.review-skip.outcome"] = "skipped"
        expected = {
            **decision,
            "run_web": "true",
            "run_review_tests": str("test-macos" in workers).lower(),
            "run_review_architecture": str(decision["selection"] == "review").lower(),
        }
        for name, proof in self.validation_jobs["github_actions"]["steps"].items():
            key, job = jobs[proof["job"]]
            step = next(s for s in job["steps"] if s.get("name") == name)
            for flag, expr in job.get("env", {}).items():
                if flag.startswith("RUN_"):
                    values[f"env.{flag}"] = str(self.condition(expr, values)).lower()
            runs = key in workers and (
                "if" not in step or self.condition(step["if"], values)
            )
            self.assertEqual(runs, expected[proof["flag"]] == "true", name)

    def workflow_decision(self, repo, base, head, event, output):
        steps = {s.get("id"): s for s in self.github["jobs"]["changes"]["steps"]}

        def run_step(name, *expected, **env):
            result = subprocess.run(
                ["bash", "-e", "-c", steps[name]["run"]],
                cwd=repo.root,
                env={
                    "PATH": os.environ["PATH"],
                    "PYTHONDONTWRITEBYTECODE": "1",
                    "GITHUB_EVENT_NAME": event,
                    "GITHUB_REF": "refs/heads/main",
                    "GITHUB_SHA": head,
                    "GITHUB_RUN_ATTEMPT": "1",
                    "GITHUB_REPOSITORY": "owner/repo",
                    "GITHUB_RUN_ID": "17",
                    "GITHUB_JOB": "changes",
                    "RUNNER_TEMP": str(output.parent),
                    "CI_DEFAULT_BRANCH": "main",
                    **env,
                },
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout.splitlines(), list(expected))

        run_step(
            "classify",
            CI_EVENT=event,
            CI_BASE_SHA=base,
            CI_HEAD_SHA=head,
            CI_DECISION_PATH=str(output.with_suffix(".json")),
            GITHUB_OUTPUT=str(output),
        )
        decision = dict(line.split("=", 1) for line in output.read_text().splitlines())
        diagnostic = json.loads(output.with_suffix(".json").read_text())
        self.assertEqual(diagnostic["requested_scope"], decision["selection"])
        self.assertEqual(diagnostic["stage"], "classification")
        if event in {"workflow_dispatch", "schedule"}:
            self.assertEqual(diagnostic["reason"], "intentional_full")
        self.assertEqual(decision["tree"], repo.git("rev-parse", "HEAD^{tree}"))
        run_models = self.condition(
            steps["tla"]["if"],
            {"steps.classify.outputs.tla_specs": decision["tla_specs"]},
        )
        if run_models:
            specs = decision["tla_specs"]
            run_step(
                "tla",
                "--",
                *specs.split(),
                *(f"1 invocation(s) of tla:{name}" for name in specs.split()),
                TLA_SPECS=specs,
            )
            (output.parent / "suite-results.jsonl").unlink()
        run_step(
            "verify",
            CI_BASE_SHA=base,
            CI_HEAD_SHA=head,
            CI_DECISION=json.dumps(decision),
            CI_MODEL_RESULT="success" if run_models else "skipped",
        )
        return decision

    def test_tool_installs_require_a_proven_skip(self):
        from Tools.CI.Sources.ci_controls import controls

        job = self.github["jobs"]["test-tools"]
        steps = job["steps"]
        predicted = {
            row["step"]: row["command"]
            for row in controls(
                repository_root(__file__), self.validation_jobs, Decision("tools", "")
            )
            if row["job"] == job["name"] and row["role"] == "installation"
        }
        setup = next(step for step in steps if step.get("id") == "setup")
        self.assertEqual(
            setup["run"], "python3 -m Tools.CI.Sources.ci_observation setup"
        )
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary) / "setup"
            subprocess.run(
                ["bash", "-e", "-c", setup["run"]],
                cwd=repository_root(__file__),
                env={
                    "PATH": os.environ["PATH"],
                    "GITHUB_OUTPUT": str(output),
                    "GITHUB_JOB": "test-tools",
                    "GITHUB_REPOSITORY": "owner/repo",
                    "GITHUB_SHA": "a" * 40,
                    "GITHUB_RUN_ID": "17",
                    "GITHUB_RUN_ATTEMPT": "1",
                    "RUNNER_TEMP": temporary,
                    "CI_TOOL_GROUPS": "Reports",
                },
                check=True,
            )
            self.assertEqual(
                output.read_text().splitlines(), ["npm=false", "bundler=false"]
            )
        for name, key in (
            ("Install site dependencies", "npm"),
            ("Install locked Ruby dependencies", "bundler"),
        ):
            step = next(step for step in steps if step.get("name") == name)
            self.assertLess(steps.index(setup), steps.index(step))
            self.assertEqual(step["run"], predicted.pop(name))
            self.assertEqual(step["if"], f"steps.setup.outputs.{key} != 'false'")
        self.assertFalse(predicted)

    def test_report_edit_runs_reports_and_its_downstream_tests(self):
        with tempfile.TemporaryDirectory() as directory:
            repo = GitRepository(directory)
            module = "Tools/Reports/Sources/summary.py"
            repo.write(module, "total = 1\n")
            repo.write("Tools/Tests/README.md", "Shared fixtures")
            for group in ("Reports", "Dashboard"):
                repo.write(
                    f"Tools/{group}/Tests/test_summary.py",
                    "import unittest\nfrom Tools.Reports.Sources.summary import total\n"
                    "class Summary(unittest.TestCase):\n"
                    "    def test_total(self): self.assertEqual(total, 2)\n",
                )
            repo.write(
                "Tools/Unrelated/Tests/test_other.py", "raise AssertionError()\n"
            )
            base = repo.commit()
            repo.write(module, "total = 2\n")
            head = repo.commit()
            decision = self.workflow_decision(
                repo, base, head, "pull_request", repo.root / "output"
            )
            job = self.github["jobs"]["test-tools"]
            values = self.worker_values(decision)
            values["needs.changes.outputs.tool_groups"] = decision["tool_groups"]
            groups = self.condition(job["env"]["CI_TOOL_GROUPS"], values)
            self.assertEqual(groups, "Dashboard Reports")
            env = {
                "PATH": os.environ["PATH"],
                "RUNNER_TEMP": directory,
                "GITHUB_JOB": "test-tools",
                "GITHUB_REPOSITORY": "owner/repo",
                "GITHUB_SHA": head,
                "GITHUB_RUN_ID": "17",
                "GITHUB_RUN_ATTEMPT": "1",
                "CI_TOOL_GROUPS": groups,
            }
            for step in job["steps"]:
                if step.get("name") == "Python and Ruby tool tests":
                    result = subprocess.run(
                        ["bash", "-e", "-c", step["run"]],
                        cwd=repo.root,
                        env=env,
                        text=True,
                        capture_output=True,
                    )
                    self.assertEqual(result.returncode, 0, result.stderr)
            rows = ci_observation.results_path(env).read_text().splitlines()
            self.assertCountEqual(
                [json.loads(row)["suite"] for row in rows],
                ["python:group:Dashboard", "python:group:Reports", "ruby:empty"],
            )

    def test_workflow_selects_workers_and_steps_for_pinned_changes(self):
        all_workers = self.github_workers
        # Even an empty assignment must be verified by the Linux web check.
        web = {"test-web"}
        review = web | {"format", "architecture", "test-macos"}
        tools = web | {"format", "test-tools"}
        # Replay the full #806 diff with its Python modules under Reports.
        audit = [
            "CI_COST.md",
            "Tools/README.md",
            "Tools/Reports/Sources/ci_cost.py",
            "Tools/Reports/Sources/ci_cost_actions.py",
            "Tools/Reports/Sources/ci_cost_circleci.py",
            "Tools/Reports/Sources/ci_cost_selection.py",
            "Tools/Reports/Tests/test_ci_cost.py",
            "Tools/Reports/Tests/test_ci_cost_actions.py",
            "Tools/Reports/Tests/test_ci_cost_circleci.py",
            "Tools/Reports/Tests/test_ci_cost_selection.py",
        ]
        editor = "Web/SubwayMosaic/src/sign.ts"
        model = "Specifications/Where/Lifecycle/Lifecycle.tla"
        production = "Apple/Apps/Where/WhereCore/Sources/Core.swift"
        test = "Apple/Apps/Where/WhereCore/Tests/Replica.swift"
        reader = "Apple/Apps/MrReview/App/Sources/Scene.swift"

        def check_workers(decision, event, workers, specs):
            self.assertEqual(decision["tla_specs"], specs)
            values = self.worker_values(decision)
            values["github.event_name"] = event
            self.assertEqual(self.selected_workers(values), workers)
            self.assert_worker_steps_match_evidence(workers, decision, values)

        # Exercise path combinations directly against the workflow conditions.
        # The pinned runs below cover Git, the shell steps and model verification.
        for paths, workers, specs in (
            ([model], web, "Lifecycle"),
            ([".circleci/Tests/test_worker.py"], tools, ""),
            ([".agents/skills/demo/agents/openai.yaml"], tools, ""),
            (
                ["Web/Flyover/src/app.ts", "Tools/Tests/test_flyover.py", model],
                tools,
                "Lifecycle",
            ),
            ([".bumper/Sources/Rules.swift", production], all_workers, ""),
            (["Tools/Tests/command_test.rb", model], tools, "Lifecycle"),
            ([*audit, production], all_workers, ""),
            ([production], all_workers, ""),
            ([editor], web, ""),
            ([editor, model], web, "Lifecycle"),
            ([editor, production], all_workers, ""),
        ):
            with self.subTest(paths=paths):
                check_workers(
                    path_inputs(paths).outputs(), "pull_request", workers, specs
                )

        cases = (
            ("pull_request", ["README.md"], web, ""),
            ("pull_request", audit, tools, ""),
            (
                "pull_request",
                ["BumperBowling.swift", ".bumper/Tests/Rules.swift"],
                tools | {"architecture"},
                "",
            ),
            ("pull_request", [".circleci/snapshot-shards.json"], all_workers, ""),
            ("pull_request", [test, model], all_workers, "Lifecycle"),
            ("pull_request", [reader, model], review, "Lifecycle"),
            ("pull_request", [".github/workflows/ci.yml"], all_workers, ""),
            ("pull_request", [], all_workers, "Another Lifecycle"),
            ("workflow_dispatch", ["README.md"], all_workers, "Another Lifecycle"),
            ("schedule", ["README.md"], all_workers, "Another Lifecycle"),
        )
        with tempfile.TemporaryDirectory(prefix="CI workflow ü ") as directory:
            root = Path(directory) / "checkout"
            write_model(root, "Lifecycle")
            write_model(root, "Another")
            checker = root / "tla-check"
            checker.write_text(
                '#!/bin/bash\nprintf "%s\\n" "$@"\nshift\n'
                'for spec in "$@"; do python3 -m Tools.CI.Sources.ci_observation result "tla:$spec" 0; done\n'
            )
            checker.chmod(0o755)
            repo = GitRepository(root)
            head = repo.base
            for index, (event, paths, workers, specs) in enumerate(cases):
                with self.subTest(event=event, paths=paths):
                    base = head
                    for path in paths:
                        repo.write(path, f"change {index}")
                    head = repo.commit() if paths else base
                    output = Path(directory) / f"output-{index}"
                    decision = self.workflow_decision(repo, base, head, event, output)
                    check_workers(decision, event, workers, specs)
                    if event == "schedule":
                        self.assertEqual(decision["selection"], "nightly")
                        self.assertEqual(
                            {
                                flag
                                for flag, value in decision.items()
                                if flag.startswith("run_") and value != "true"
                            },
                            set(),
                        )

    def test_nightly_credentials_only_reach_the_pinned_native_controller(self):
        jobs = self.github["jobs"]
        config = self.validation_jobs["github_actions"]
        native = jobs["nightly-native"]
        self.assertEqual(native["needs"], "changes")
        self.assertEqual(native["runs-on"], "ubuntu-latest")
        self.assertGreater(native["timeout-minutes"], 120)
        checkout, controller = native["steps"]
        self.assertEqual(
            checkout["with"], {"ref": "${{ github.sha }}", "persist-credentials": False}
        )
        self.assertEqual(
            jobs["changes"]["steps"][0]["with"]["ref"], "${{ github.sha }}"
        )
        self.assertEqual(controller["name"], config["nightly_native_step"])
        self.assertEqual(
            controller["run"], "python3 -m Tools.CI.Sources.ci_nightly_native"
        )
        self.assertEqual(
            controller["env"],
            {
                "CI_DEFAULT_BRANCH": "${{ github.event.repository.default_branch }}",
                "CIRCLECI_TOKEN": "${{ secrets.INSTALLER_CIRCLECI_TOKEN }}",
                "CIRCLECI_PROJECT_SLUG": "${{ vars.INSTALLER_CIRCLECI_PROJECT }}",
                "CIRCLECI_PIPELINE_DEFINITION_ID": "${{ vars.INSTALLER_CIRCLECI_PIPELINE }}",
            },
        )
        self.assertEqual(
            json.dumps(self.github).count("secrets.INSTALLER_CIRCLECI_TOKEN"), 1
        )
        self.assertNotIn("continue-on-error", controller)
        self.assertNotIn("continue-on-error", native)
        marker = jobs["nightly-complete"]
        self.assertEqual(set(marker["needs"]), jobs.keys() - {"nightly-complete"})
        self.assertEqual(
            marker["steps"][0]["name"],
            config["nightly_complete_step"] + " ${{ github.sha }}",
        )

    def test_nightly_marker_requires_the_controller_and_every_successful_worker(self):
        jobs = self.github["jobs"]
        controller = jobs["nightly-native"]["if"]
        marker = jobs["nightly-complete"]["if"]
        values = self.worker_values({"run_native": "true"})
        values.update(
            {
                "github.event_name": "schedule",
                "github.ref": "refs/heads/main",
                "github.event.repository.default_branch": "main",
                "success()": True,
                "contains(needs.*.result, 'skipped')": False,
            }
        )
        for override, run, complete in (
            ({}, True, True),
            ({"github.event_name": "pull_request"}, False, False),
            ({"github.event_name": "workflow_dispatch"}, False, False),
            ({"github.event_name": "push"}, False, False),
            ({"github.ref": "refs/heads/topic"}, False, False),
            ({"github.event.repository.default_branch": "topic"}, False, False),
            ({"needs.changes.outputs.run_native": "false"}, False, False),
            ({"needs.changes.outputs.run_native": ""}, True, False),
            ({"needs.changes.outputs.verified": ""}, True, False),
            ({"success()": False}, True, False),
            ({"contains(needs.*.result, 'skipped')": True}, True, False),
        ):
            with self.subTest(override=override):
                self.assertEqual(self.condition(controller, values | override), run)
                self.assertEqual(self.condition(marker, values | override), complete)

    def test_conditional_checks_only_narrow_after_verified_classification(self):
        jobs = self.github["jobs"]
        checks = {
            ("format", "Test lint rules"): "run_tools",
            ("test-tools", "RegionKit boundary converter tests"): "run_boundary_tests",
            ("test-tools", "RegionKit offline reproduction"): "run_region_check",
            ("test-macos", "Host-side regression tests"): "run_host_tests",
            (
                "architecture",
                "Validate and enforce architecture",
            ): "run_architecture_rules",
        }
        for result, verified, flag in itertools.product(
            ("success", "failure"), ("success", ""), ("true", "false", "")
        ):
            with self.subTest(result=result, verified=verified, flag=flag):
                decision = {name: flag for name in jobs["changes"]["outputs"]}
                values = self.worker_values(decision, result=result, verified=verified)
                expected = (
                    result != "success" or verified != "success" or flag != "false"
                )
                for (job, name), output in checks.items():
                    step = next(s for s in jobs[job]["steps"] if s.get("name") == name)
                    self.assertIn(f"needs.changes.outputs.{output}", step["if"])
                    self.assertEqual(self.condition(step["if"], values), expected)
                installer = jobs["test-macos"]["env"]["RUN_INSTALLER_PREFLIGHT"]
                self.assertEqual(self.condition(installer, values), expected)
                architecture = [
                    s["run"]
                    for s in jobs["architecture"]["steps"]
                    if s.get("run", "").startswith("./test ")
                    and self.condition(s["if"], values)
                ]
                command = "./test --architecture-only"
                self.assertEqual(
                    architecture,
                    [command if expected else command + " --skip-rule-tests"],
                )

    def test_linux_checks_every_affected_spec_even_for_mixed_changes(self):
        classifier = self.github["jobs"]["changes"]
        step = next(s for s in classifier["steps"] if s.get("id") == "tla")
        catalog = self.validation_jobs["github_actions"]
        self.assertEqual(
            step["name"],
            catalog["tla_check_step"] + " ${{ steps.classify.outputs.tla_specs }}",
        )
        verify = next(s for s in classifier["steps"] if s.get("id") == "verify")
        self.assertEqual(
            verify["name"],
            catalog["selection_step"] + " ${{ steps.classify.outputs.selection }}",
        )
        self.assertEqual(
            verify["env"],
            {
                "CI_BASE_SHA": classifier["steps"][1]["env"]["CI_BASE_SHA"],
                "CI_HEAD_SHA": classifier["steps"][1]["env"]["CI_HEAD_SHA"],
                "CI_DECISION": "${{ toJSON(steps.classify.outputs) }}",
                "CI_MODEL_RESULT": "${{ steps.tla.outcome }}",
                "CI_DEFAULT_BRANCH": "${{ github.event.repository.default_branch }}",
            },
        )
        self.assertLess(
            classifier["steps"].index(step), classifier["steps"].index(verify)
        )
        self.assertNotIn("if", verify)
        self.assertNotIn("continue-on-error", verify)
        self.assertEqual(step["timeout-minutes"], 30)
        self.assertNotIn("continue-on-error", step)
        self.assertLess(step["timeout-minutes"], classifier["timeout-minutes"])
        # The launcher gets the pinned Java toolchain through mise.
        self.assertNotIn("TLA_JAVA", step["env"])
        self.assertIn(
            "jdx/mise-action@v5",
            [
                s.get("uses")
                for s in classifier["steps"][: classifier["steps"].index(step)]
            ],
        )
        self.assertEqual(
            step["env"]["TLA_SPECS"], "${{ steps.classify.outputs.tla_specs }}"
        )
        specs = "LaunchLifecycle LogRouting"
        for names in ("", specs):
            self.assertEqual(
                self.condition(step["if"], {"steps.classify.outputs.tla_specs": names}),
                bool(names),
            )
        with tempfile.TemporaryDirectory() as directory:
            checker = Path(directory) / "tla-check"
            checker.write_text('#!/bin/bash\nprintf "%s\\n" "$@"\nexit 42\n')
            checker.chmod(0o755)
            result = subprocess.run(
                ["bash", "-e", "-c", step["run"]],
                env={**step["env"], "TLA_SPECS": specs},
                cwd=directory,
                text=True,
                capture_output=True,
            )
            self.assertEqual(result.stdout.splitlines(), ["--", *specs.split()])
            self.assertEqual(result.returncode, 42, result.stderr)

    def test_classifier_timeout_or_missing_verification_fails_required_lint(self):
        jobs = self.github["jobs"]
        gate = next(
            step
            for step in jobs["format"]["steps"]
            if step.get("name") == "Require successful TLA+ checks"
        )
        self.assertNotIn("continue-on-error", gate)
        # A whole-job timeout can leave no outputs. A model failure can leave
        # the decision intact but prevent the verification step from running.
        no_workers = {key: "false" for key in jobs["changes"]["outputs"]}
        for result, verified, decision in (
            ("failure", "", {}),
            ("cancelled", "", {}),
            ("success", "", {}),
            ("failure", "skipped", no_workers),
            ("failure", "failure", no_workers),
            ("success", "", no_workers),
            ("failure", "success", no_workers),
        ):
            with self.subTest(result=result, verified=verified, decision=decision):
                values = self.worker_values(decision, result=result, verified=verified)
                self.assertEqual(self.selected_workers(values), self.github_workers)
                self.assertEqual(
                    self.condition(gate["if"], values), verified != "success"
                )
        result = subprocess.run(["bash", "-e", "-c", gate["run"]], capture_output=True)
        self.assertNotEqual(result.returncode, 0)

    def test_full_ci_discovers_the_review_coverage_guards(self):
        for job in ("test-tools", "format"):
            checks = [
                step
                for step in self.github["jobs"][job]["steps"]
                if step.get("run")
                == "python3 -m Tools.CI.Sources.ci_observation checks"
            ]
            self.assertEqual(len(checks), 1)
            self.assertEqual(
                checks[0]["env"]["CI_SELECTION"], "${{ toJSON(needs.changes) }}"
            )
        self.assertEqual(
            set(ci_observation.tool_checks("all")),
            {
                "python:.circleci/Tests",
                "snapshot-shards:check",
                "npm:stuff-web-tooling:test:lint",
            },
        )

    def test_named_tool_tests_still_resolve_in_skipped_workers(self):
        # A full checkout is needed to verify named workflow targets. Let the
        # runner discover those cases without importing another group's tests here.
        targets = {
            match[0]: test_group(match[1].replace(".", "/") + ".py")
            for match in re.finditer(
                r"\b(Tools\.(?:\w+\.)?Tests\.test_\w+)(?:\.\w+)*",
                json.dumps([self.github, self.continued]),
            )
        }
        self.assertTrue(targets)
        command = [
            sys.executable,
            "-m",
            "Tools.Testing.tool_tests",
            "--list",
            "--language",
            "python",
        ]
        for group in sorted(set(targets.values())):
            command.extend(["--group", group])
        output = subprocess.check_output(
            command, cwd=repository_root(__file__), text=True
        )
        names = [json.loads(line)["id"] for line in output.splitlines()]
        for target in targets:
            with self.subTest(target=target):
                self.assertTrue(
                    any(
                        name == target or name.startswith(target + ".")
                        for name in names
                    ),
                    f"No test found for workflow target {target}",
                )

    def test_focused_ios_jobs_keep_swift_checks_from_tool_tests_and_builder(self):
        checks = self.continued["commands"]["check_swift_inputs"]["steps"]
        command = "\n".join(step["run"]["command"] for step in checks)
        for check in (
            "python3 -m unittest Tools.Architecture.Tests.test_direct_imports",
            "python3 -m Tools.Architecture.Sources.swift_layout_lint",
            "tuist inspect dependencies --only implicit",
        ):
            self.assertIn(check, command)
        for job in ("mr-review-ios", "build-ios-tests"):
            self.assertIn("check_swift_inputs", self.continued["jobs"][job]["steps"])

    def test_review_job_runs_all_and_only_product_bundles(self):
        steps = self.continued["jobs"]["mr-review-ios"]["steps"]
        command = next(
            step["run_with_timeout"]["command"]
            for step in steps
            if "run_with_timeout" in step
        )
        self.assertTrue(
            command.startswith("python3 .circleci/mr_review_tests.py run -- ")
        )
        self.assertNotIn("Tests", command)
        self.assertIn("--record never", command)
        self.assertIn("--skip-host-tests", command)
        for check in ("mr_review_tests.py hydrate", "mr_review_tests.py verify"):
            self.assertIn(check, json.dumps(steps))

    def test_mac_selection_precedes_the_build_and_binds_the_worker_artifact(self):
        jobs = self.continued["jobs"]
        self.assertNotIn("where-core-ios", jobs)
        steps = jobs["build-ios-tests"]["steps"]
        self.assertEqual(steps[0], "pin_validation_event")
        self.assertTrue(steps[1]["prepare_builder"]["validate_selection"])
        self.assertIn("comparison/builder-decision.json", json.dumps(steps))
        self.assertIn("comparison/ownership-audit.json", json.dumps(steps))
        commands = [
            step.get("run", step.get("run_with_timeout", {})).get("command", "")
            for step in steps
            if isinstance(step, dict)
        ]
        preview = commands.index("python3 .circleci/selection.py prepare")
        build = commands.index("python3 .circleci/selection.py build")
        bind = commands.index("python3 .circleci/selection.py bind")
        self.assertLess(preview, build)
        self.assertLess(build, bind)
        paths = next(
            step["persist_to_workspace"]["paths"]
            for step in steps
            if "persist_to_workspace" in step
        )
        self.assertIn("selection.json", paths)
        self.assertIn("manifest.json", paths)
        for job, worker, scheme in (
            ("test-ios", "units", "Stuff-iOS-FullTests"),
            ("snapshot", "snapshots", "StuffSnapshotTests"),
        ):
            steps = jobs[job]["steps"]
            self.assertEqual(steps[0], "pin_validation_event")
            self.assertEqual(steps[1]["prepare_worker"]["worker"], worker)
            self.assertIn(f"selection.py run {worker}", json.dumps(steps))
            export = next(
                step["export_test_results"]
                for step in steps
                if "export_test_results" in step
            )
            self.assertEqual(scheme, export["scheme"])
            comparison = next(
                s["compare_results"] for s in steps if "compare_results" in s
            )
            self.assertEqual(comparison["worker"], worker)
        self.assertIn(
            "--require-scheme",
            json.dumps(self.continued["commands"]["export_test_results"]),
        )
        pins = self.continued["commands"]["pin_validation_event"]["steps"][0]["run"][
            "environment"
        ]
        setup = self.setup["jobs"]["select-workflows"]["environment"]
        for key in (
            "CI_PIPELINE_ID",
            "CI_MANUAL_FULL_GATE",
            "CI_BASE_SHA",
            "CI_HEAD_SHA",
            "CI_CHECKOUT_SHA",
            "CI_PR_NUMBER",
            "CI_REPOSITORY",
        ):
            self.assertEqual(pins[key], setup[key])
        self.assertEqual(
            pins["CI_VALIDATION_SCOPE"], "<< pipeline.parameters.validation_scope >>"
        )
        self.assertEqual(
            pins["CI_OWNERSHIP_RESULT"], "<< pipeline.parameters.ownership_result >>"
        )

    def test_build_skips_fixture_only_with_positive_unit_only_evidence(self):
        steps = self.continued["jobs"]["build-ios-tests"]["steps"]
        scripts = [
            step["run"]["command"]
            for step in steps
            if "run" in step
            and "installer_snapshot_fixture.py" in step["run"]["command"]
        ]
        self.assertEqual(len(scripts), 2)
        stub = """
            python3() {
                if [[ "$2" == needs-snapshots ]]; then
                    echo "$NEEDS_SNAPSHOTS"
                    return "$STATUS"
                fi
                echo "$2"
            }
        """
        for decision, status, success in (
            ("yes", 0, True),
            ("no", 0, True),
            ("no", 42, False),
            ("unknown", 0, False),
        ):
            with (
                self.subTest(decision=decision, status=status),
                tempfile.TemporaryDirectory() as root,
            ):
                result = subprocess.run(
                    ["bash", "-e", "-c", stub + "\n".join(scripts)],
                    cwd=root,
                    env={
                        "TEST_WORKDIR": root,
                        "NEEDS_SNAPSHOTS": decision,
                        "STATUS": str(status),
                    },
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(result.returncode == 0, success, result.stderr)
                self.assertEqual(
                    result.stdout.strip(), "prepare" if decision == "yes" else ""
                )
                if success:
                    key = (Path(root) / "installer-site-fixture.key").read_text()
                    self.assertEqual(
                        key.strip(), "key" if decision == "yes" else "no-snapshots"
                    )

    def test_workers_fail_on_missing_assignments_and_skip_only_verified_empty_work(
        self,
    ):
        commands = self.continued["commands"]
        prepare = commands["prepare_worker"]["steps"]
        index = next(i for i, step in enumerate(prepare) if "run" in step)
        preflight = prepare[index]["run"]["command"]
        self.assertLess(
            prepare.index({"attach_workspace": {"at": "ci-test-build"}}),
            index,
        )
        self.assertEqual(prepare[-1], "validate_simulator_environment")
        simulator = commands["validate_simulator_environment"]["steps"][0]["run"][
            "command"
        ]
        stub = """
            xcrun() { echo "iOS 27.2 test"; }
            function ./simulator { echo test; }
            python3() {
                case "$2" in
                    assign)
                        case "$MODE" in
                            missing) return 0 ;;
                            stale) return 42 ;;
                            no-report) touch "$TEST_WORKDIR/assignment.txt" ;;
                            empty) touch "$TEST_WORKDIR/assignment.txt"
                                   echo '{}' > "$TEST_WORKDIR/comparison.json" ;;
                            assigned) echo "Suite" > "$TEST_WORKDIR/assignment.txt" ;;
                        esac ;;
                    run) echo "Executed $3" ;;
                    *) exit 1 ;;
                esac
            }
        """
        for job, worker in (("test-ios", "units"), ("snapshot", "snapshots")):
            steps = self.continued["jobs"][job]["steps"]
            execute = next(
                s["run_with_timeout"]["command"]
                for s in steps
                if "run_with_timeout" in s
            )
            script = "\n".join(
                (
                    stub,
                    preflight.replace("<< parameters.worker >>", worker),
                    'source "$BASH_ENV"',
                    f"(\n{simulator}\n)",
                    execute,
                )
            )
            for mode, inventory in (
                ("assigned", "no"),
                ("empty", "no"),
                ("empty", "yes"),
                ("stale", "no"),
                ("missing", "no"),
                ("no-report", "no"),
            ):
                with (
                    self.subTest(job=job, mode=mode, inventory=inventory),
                    tempfile.TemporaryDirectory() as root,
                ):
                    (Path(root) / ".circleci").mkdir()
                    (
                        Path(root) / ".circleci/validate_snapshot_inventory.sh"
                    ).write_text(f'[[ "$1" == --needed ]] && echo {inventory}\n')
                    env = Path(root) / "env"
                    env.touch()
                    result = subprocess.run(
                        ["bash", "-e", "-c", script],
                        env={"TEST_WORKDIR": root, "BASH_ENV": str(env), "MODE": mode},
                        cwd=root,
                        capture_output=True,
                        text=True,
                    )
                    self.assertEqual(
                        result.returncode == 0,
                        mode in ("assigned", "empty"),
                        result.stderr,
                    )
                    self.assertEqual(
                        f"Executed {worker}" in result.stdout, mode == "assigned"
                    )
                    self.assertEqual(
                        "Selected simulator: test" in result.stdout,
                        mode == "assigned"
                        or (worker == "units" and inventory == "yes"),
                    )

    def test_coverage_depends_on_every_native_worker_and_uses_the_shared_workspace(
        self,
    ):
        jobs = self.continued["jobs"]
        workflow = {
            key: value
            for item in self.native_workflow["jobs"]
            for key, value in item.items()
        }
        self.assertEqual(workflow["verify-coverage"]["name"], "Verify iOS coverage")
        self.assertEqual(
            set(workflow["verify-coverage"]["requires"]),
            {workflow[key]["name"] for key in ("test-ios", "snapshot")},
        )
        for key in ("test-ios", "snapshot"):
            self.assertEqual(
                workflow[key]["requires"], [workflow["build-ios-tests"]["name"]]
            )
        comparison = self.continued["commands"]["compare_results"]["steps"]
        self.assertEqual(
            comparison[-1],
            {"persist_to_workspace": {"root": "ci-results", "paths": ["results"]}},
        )
        snapshots = jobs["snapshot"]["steps"]
        self.assertIn(
            './snapshot-shards hydrate --assignment "$assignment"',
            str(snapshots),
        )
        self.assertIn(
            '--assignment "$TEST_WORKDIR/assignment.txt"',
            str(snapshots),
        )
        self.assertLess(
            next(i for i, s in enumerate(snapshots) if "compare_results" in s),
            next(
                i
                for i, s in enumerate(snapshots)
                if "circleci-agent step halt" in str(s)
            ),
        )
        verifier = jobs["verify-coverage"]
        self.assertEqual(verifier["executor"], "linux")
        self.assertEqual(verifier["environment"]["GIT_LFS_SKIP_SMUDGE"], "1")
        steps = verifier["steps"]
        self.assertEqual(
            steps[:3],
            [
                "checkout_without_lfs",
                "pin_validation_event",
                {"attach_workspace": {"at": "ci-test-build"}},
            ],
        )
        self.assertEqual(
            steps[3]["run"]["command"], "python3 .circleci/verify_coverage.py"
        )
        self.assertEqual(
            steps[4]["store_artifacts"]["path"], "ci-test-build/coverage.json"
        )

    def test_circleci_only_allocates_workers_for_the_selected_scope(self):
        workflow = self.native_workflow
        self.assertIn(
            'pipeline.parameters.manual_full_gate == "true"', workflow["when"]
        )
        self.assertIn('pipeline.git.branch == "main"', workflow["when"])
        self.assertIn("NO-CI", workflow["when"])
        native = {"build-ios-tests", "test-ios", "snapshot", "verify-coverage"}
        jobs = {
            "full": native,
            "skip": {"validation-skipped"},
            "mr_review": {"mr-review-ios"},
            "candidate": native,
        }
        for manual, scope in itertools.product((False, True), jobs):
            values = {
                "pipeline.parameters.manual_full_gate": str(manual).lower(),
                "pipeline.parameters.validation_scope": scope,
            }
            selected = {
                key
                for item in workflow["jobs"]
                for key, options in item.items()
                if self.condition(options["filters"], values)
            }
            expected = jobs["full" if manual else scope]
            self.assertEqual(selected, expected, values)
        job = self.continued["jobs"]["validation-skipped"]
        self.assertIn("docker", self.continued["executors"][job["executor"]])
        for key, scope in (
            ("validation-skipped", "skip"),
            ("mr-review-ios", "mr_review"),
        ):
            steps = self.continued["jobs"][key]["steps"]
            self.assertEqual(steps[0], "pin_validation_event")
            self.assertIn(
                f"python3 -m Tools.CI.Sources.ci_circleci_policy {scope}",
                json.dumps(steps),
            )
        self.assertNotIn("checkout_without_lfs", job["steps"])

    def test_circleci_allocates_one_web_mac_only_for_selected_events(self):
        workflow = self.continued["workflows"][web_evidence.WORKFLOW]
        self.assertEqual(workflow["jobs"], [{"test-web": {"name": web_evidence.JOB}}])
        defaults = {
            "pipeline.parameters.manual_full_gate": "false",
            "pipeline.parameters.web_scope": "run",
            "pipeline.event.name": "pull_request",
            "pipeline.git.branch": "topic",
            "pipeline.event.github.pull_request.base.ref": "main",
            "pipeline.event.github.pull_request.title matches /.*NO-CI.*/": False,
        }
        for override, active in (
            ({}, True),
            ({"pipeline.parameters.web_scope": "skip"}, False),
            (
                {"pipeline.event.github.pull_request.title matches /.*NO-CI.*/": True},
                False,
            ),
            ({"pipeline.event.github.pull_request.base.ref": "topic"}, False),
            ({"pipeline.event.name": "push"}, False),
            ({"pipeline.event.name": "push", "pipeline.git.branch": "main"}, True),
            ({"pipeline.event.name": "schedule", "pipeline.git.branch": "main"}, False),
            ({"pipeline.event.name": "api"}, False),
            (
                {
                    "pipeline.event.name": "api",
                    "pipeline.parameters.manual_full_gate": "true",
                },
                True,
            ),
        ):
            with self.subTest(override=override):
                self.assertEqual(
                    self.condition(workflow["when"], defaults | override), active
                )
        job = self.continued["jobs"]["test-web"]
        self.assertIn("macos", self.continued["executors"][job["executor"]])
        self.assertEqual(job.get("parallelism", 1), 1)
        pin, execute, proof, diagnostics = job["steps"]
        self.assertEqual(pin, "pin_validation_event")
        command = execute["run_with_timeout"]["command"]
        self.assertEqual(command.count("python3 -m Tools.CI.Sources.web_worker"), 1)
        self.assertIn(
            '--assignment "$TMPDIR/web-assignment.json" --output ci-web-results',
            command,
        )
        self.assertEqual(
            proof["store_artifacts"],
            {"path": "ci-web-results/web.json", "destination": "comparison/web.json"},
        )
        self.assertEqual(diagnostics["store_artifacts"]["path"], "ci-web-results")

    def test_where_release_builds_run_only_in_the_daily_main_workflow(self):
        daily = self.validation_jobs["daily_where_audiences"]
        workflows = self.continued["workflows"]
        audience_jobs = [
            (name, item["build-where-audiences"])
            for name, workflow in workflows.items()
            for item in workflow["jobs"]
            if "build-where-audiences" in item
        ]
        self.assertEqual(audience_jobs, [(daily["workflow"], {"name": daily["job"]})])
        conditions = {
            'pipeline.event.name == "schedule"',
            'pipeline.git.branch == "main"',
            'pipeline.config.ref == "refs/heads/main"',
        }
        workflow_condition = workflows[daily["workflow"]]["when"]
        self.assertEqual(set(workflow_condition.split(" and ")), conditions)
        self.assertIn(
            f"({workflow_condition})",
            self.setup["workflows"]["Select workflows"]["when"],
        )
        audience = self.continued["jobs"]["build-where-audiences"]
        self.assertIn("macos", self.continued["executors"][audience["executor"]])
        self.assertEqual(audience["parallelism"], 2)
        commands = "\n".join(
            step["run"]["command"] for step in audience["steps"] if "run" in step
        )
        self.assertIn('0) scheme="Where Beta"', commands)
        self.assertIn('1) scheme="Where App Store"', commands)

    def test_schedule_halts_before_continuation_only_after_verified_success(self):
        steps = self.setup["jobs"]["select-workflows"]["steps"]
        gate = next(step["when"] for step in steps[:-1] if "when" in step)
        self.assertEqual(
            gate["condition"],
            {
                "and": [
                    {"equal": ["schedule", "<< pipeline.event.name >>"]},
                    {"equal": ["false", "<< pipeline.parameters.manual_full_gate >>"]},
                ]
            },
        )
        command = gate["steps"][0]["run"]["command"]
        shell = """
            proof_status="$1"
            python3() { [[ "$*" == "-m Tools.CI.Sources.ci_daily_audiences" ]] || exit 99; return "$proof_status"; }
            circleci-agent() { [[ "$*" == "step halt" ]] || exit 99; echo halted; }
        """
        for proof_status, expected in ((0, "halted"), (1, ""), (2, "")):
            with self.subTest(proof_status=proof_status):
                result = subprocess.check_output(
                    [
                        "bash",
                        "-eu",
                        "-c",
                        shell + command,
                        "selector",
                        str(proof_status),
                    ],
                    text=True,
                )
                self.assertEqual(result.strip(), expected)

    def test_superseded_main_halts_only_after_uploading_its_marker(self):
        steps = self.continued["jobs"]["archive-app"]["steps"]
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
        self.assertTrue(
            any(
                "Install temporary signing material" in str(step)
                for step in steps[upload + 2 :]
            )
        )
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
                    text=True,
                )
                self.assertEqual(output.strip(), "halted" if stale else "")

    def test_distribution_plans_once_and_serializes_manual_and_event_runs(self):
        parent = json.loads(
            subprocess.check_output(
                [
                    "ruby",
                    "-ryaml",
                    "-rjson",
                    "-e",
                    "puts JSON.generate(YAML.load_file(ARGV[0]))",
                    str(
                        repository_root(__file__)
                        / ".github/workflows/installer-distribution.yml"
                    ),
                ],
                text=True,
            )
        )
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
        self.assertIn(
            "github.event_name == 'push' && 'xcode-27' || 'ubuntu-latest'",
            jobs["plan"]["runs-on"],
        )
        checkout = jobs["plan"]["steps"][0]["with"]
        self.assertIn(
            "github.event_name == 'push' && '0' || '1'", checkout["fetch-depth"]
        )
        self.assertEqual(parent["permissions"]["actions"], "read")
        self.assertEqual(parent["permissions"]["contents"], "read")
        self.assertNotIn("permissions", jobs["plan"])
        for name in ("retire", "distribute"):
            self.assertEqual(jobs[name]["needs"], "plan")
        self.assertEqual(
            jobs["plan"]["outputs"]["retire"], "${{ steps.plan.outputs.retire }}"
        )
        # A sibling may still be publishing or have a merge conflict. Cleanup
        # must run independently of both the matrix and the planner result.
        retire = jobs["retire"]["if"]
        self.assertIn("!cancelled()", retire)
        for value, cancelled, expected in (
            ("true", False, True),
            ("true", True, False),
            ("", False, False),
        ):
            self.assertEqual(
                self.condition(
                    retire,
                    {
                        "needs.plan.outputs.retire": value,
                        "cancelled()": cancelled,
                    },
                ),
                expected,
            )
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
        # Ruby and these Actions gates share the same boolean and comparison operators.
        script = f"""
            def always; true; end
            needs = JSON.parse(ARGV.fetch(0), object_class: OpenStruct)
            puts JSON.generate([{jobs["publish"]["if"]}, {jobs["publication-failed"]["if"]}])
        """
        for result, outcome, publish, expected in (
            ("success", "archived", "success", [True, False]),
            ("success", "archived", "failure", [True, True]),
            ("success", "superseded", "skipped", [False, False]),
            ("failure", "superseded", "skipped", [False, True]),
            ("failure", "", "skipped", [False, True]),
            ("success", "", "skipped", [False, True]),
        ):
            with self.subTest(result=result, outcome=outcome, publish=publish):
                needs = {
                    "archive": {"result": result, "outputs": {"outcome": outcome}},
                    "publish": {"result": publish},
                }
                actual = subprocess.check_output(
                    ["ruby", "-rjson", "-rostruct", "-e", script, json.dumps(needs)],
                    text=True,
                )
                self.assertEqual(json.loads(actual), expected)

    def test_publication_workflows_remain_separate_from_validation_selection(self):
        for name in ("Flyover Export", "Installer Archive"):
            workflow = self.continued["workflows"][name]
            self.assertNotIn("skip_validation", json.dumps(workflow))
            self.assertNotIn("validation_scope", json.dumps(workflow))
            self.assertIn('pipeline.event.name == "api"', workflow["when"])
            self.assertIn('pipeline.config.ref == "refs/heads/main"', workflow["when"])
        archive = self.continued["workflows"]["Installer Archive"]["jobs"][0]
        self.assertEqual(
            archive["archive-app"]["context"], "where-distribution-signing"
        )
