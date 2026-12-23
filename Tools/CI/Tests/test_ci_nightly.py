"""Scheduled main coverage requires one complete attempt across both providers."""

from contextlib import redirect_stderr, redirect_stdout
from dataclasses import replace
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, patch

from Tools.CI.Sources import ci_changes, ci_nightly
from Tools.CI.Sources.ci_changes import consistent_outputs, full
from Tools.CI.Tests.Support.ci_repository import ci_repository
from Tools.Tests.Support.model_fixture import write_model


class NightlyTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temp = tempfile.TemporaryDirectory(prefix="Nightly CI ü ")
        cls.addClassCleanup(temp.cleanup)
        cls.root = Path(temp.name)
        write_model(cls.root, "Lifecycle")
        write_model(cls.root, "Another")
        repo = ci_repository(cls.root)
        cls.sha = repo.base
        cls.tree = repo.git("rev-parse", "HEAD^{tree}")
        cls.config = json.loads(
            (cls.root / "Tools/CI/ci-validation-jobs.json").read_text()
        )["github_actions"]

    def setUp(self):
        self.repository = "owner/Stuff"
        self.env = {
            "PATH": os.environ["PATH"],
            "GITHUB_EVENT_NAME": "schedule",
            "GITHUB_REF": "refs/heads/main",
            "CI_DEFAULT_BRANCH": "main",
            "GITHUB_SHA": self.sha,
            "GITHUB_REPOSITORY": self.repository,
            "GITHUB_RUN_ID": "20",
            "GITHUB_RUN_ATTEMPT": "1",
            "GH_TOKEN": "token",
        }
        self.current = {
            **self.run_record(20),
            "status": "in_progress",
            "conclusion": None,
        }
        self.latest = self.run_record(19)
        self.runs = [self.current, self.latest]
        self.jobs = self.attempt(19)
        self.history = f"actions/workflows/ci.yml/runs?event=schedule&branch=main&head_sha={self.sha}&per_page=15"
        self.responses = {
            self.history: {"workflow_runs": self.runs},
            "actions/runs/19/attempts/2/jobs?per_page=100": self.jobs,
        }
        self.get = Mock(side_effect=self.responses.__getitem__)
        self.decision = replace(
            full("", nightly=True, specs=("Another", "Lifecycle")),
            review_available=True,
        )

    def run_record(self, run_id):
        return {
            "id": run_id,
            "run_number": run_id,
            "run_attempt": 2,
            "path": ".github/workflows/ci.yml",
            "event": "schedule",
            "status": "completed",
            "conclusion": "success",
            "head_branch": "main",
            "head_sha": self.sha,
            "repository": {"id": 3, "full_name": self.repository},
            "head_repository": {"id": 3},
        }

    def attempt(self, run_id, *, unchanged=False):
        config = self.config
        jobs = {}

        def step(name, skipped=False):
            return {
                "name": name,
                "status": "completed",
                "conclusion": "skipped" if skipped else "success",
            }

        for name in (
            config["classifier"],
            *config["workers"],
            *config["nightly_jobs"].values(),
        ):
            jobs[name] = {
                **step(name, unchanged and name != config["classifier"]),
                "run_id": run_id,
                "run_attempt": 2,
                "head_sha": self.sha,
                "steps": [],
            }
        jobs[config["classifier"]]["steps"] = [
            step("Agent guidance check"),
            step(
                "Verify CI selection reused"
                if unchanged
                else "Verify CI selection nightly"
            ),
            step(
                "Check affected TLA+ specifications"
                if unchanged
                else "Check affected TLA+ specifications Another Lifecycle",
                unchanged,
            ),
        ]
        if not unchanged:
            for name, declaration in config["steps"].items():
                jobs[declaration["job"]]["steps"].append(
                    step(
                        name,
                        declaration["flag"] == "run_review_architecture",
                    )
                )
            jobs["Tool Tests"]["steps"].append(step("Verified tool groups all"))
            jobs["Web Checks & Tests"]["steps"].append(
                step("Verified web pipeline 11111111-1111-1111-1111-111111111111")
            )
            jobs["Nightly iOS validation"]["steps"].append(
                step("Run full iOS validation on CircleCI")
            )
            jobs["Nightly coverage"]["steps"].append(
                step("Full nightly coverage for " + self.sha)
            )
        return {"total_count": len(jobs), "jobs": list(jobs.values())}

    def classify(self, status=0):
        stdout = io.StringIO()
        stderr = io.StringIO()
        with (
            patch.dict(os.environ, self.env, clear=True),
            patch.object(ci_nightly, "repository_root", return_value=self.root),
            patch.object(ci_nightly, "github_reader", return_value=self.get),
            redirect_stdout(stdout),
            redirect_stderr(stderr),
        ):
            self.assertEqual(ci_nightly.main(), status, stderr.getvalue())
        self.message = stderr.getvalue()
        return dict(line.split("=", 1) for line in stdout.getvalue().splitlines())

    def test_invalid_declaration_cannot_be_cleared_by_a_green_nightly(self):
        with patch.object(
            ci_changes,
            "load_declarations",
            side_effect=ci_changes.InvalidDeclaration(".ciconfig", "invalid"),
        ):
            outputs = self.classify()
        self.get.assert_not_called()
        self.assertEqual(outputs["selection"], "nightly")
        self.assertEqual(outputs["violation"], "true")
        self.assertFalse(consistent_outputs(outputs))

    def coverage(self):
        return ci_nightly.previous_coverage(
            self.get, self.repository, self.sha, 20, self.config, self.decision
        )

    def test_complete_night_skips_work_even_after_an_unchanged_night(self):
        self.runs.insert(1, self.run_record(18))
        self.responses["actions/runs/18/attempts/2/jobs?per_page=100"] = self.attempt(
            18
        )
        self.responses["actions/runs/19/attempts/2/jobs?per_page=100"] = self.attempt(
            19, unchanged=True
        )
        decision = self.classify()
        self.assertEqual(decision["selection"], "reused")
        self.assertEqual(decision["tla_specs"], "")
        self.assertTrue(
            all(
                value == "false"
                for key, value in decision.items()
                if key.startswith("run_")
            )
        )
        self.assertIn("actions/runs/18/attempts/2", self.message)
        self.assertEqual(
            [call.args[0] for call in self.get.call_args_list],
            [
                self.history,
                "actions/runs/19/attempts/2/jobs?per_page=100",
                "actions/runs/18/attempts/2/jobs?per_page=100",
            ],
        )

    def test_rerunning_a_failed_night_forces_all_work_despite_an_older_success(self):
        self.assertEqual(self.classify()["selection"], "reused")
        self.get.reset_mock()
        self.env["GITHUB_RUN_ATTEMPT"] = "2"
        self.assertEqual(self.classify(), self.decision.outputs())
        self.get.assert_not_called()

    def test_failed_or_partial_night_cannot_reuse_an_older_success(self):
        self.runs.append(self.run_record(18))
        self.responses["actions/runs/18/attempts/2/jobs?per_page=100"] = self.attempt(
            18
        )
        self.latest["conclusion"] = "failure"
        self.assertEqual(self.classify(), self.decision.outputs())
        self.get.assert_called_once_with(self.history)
        self.latest["conclusion"] = "success"
        self.jobs["jobs"].pop()
        self.assertEqual(self.classify(), self.decision.outputs())

    def test_history_absence_and_errors_force_full_without_exposing_credentials(self):
        self.runs.clear()
        self.assertEqual(self.classify(), self.decision.outputs())
        self.get.side_effect = OSError("private response")
        self.assertEqual(self.classify(), self.decision.outputs())
        self.assertIn("OSError", self.message)
        self.assertNotIn("private response", self.message)
        self.env.pop("GH_TOKEN")
        self.get.reset_mock()
        self.assertEqual(self.classify(), self.decision.outputs())
        self.get.assert_not_called()

    def test_bounded_history_of_skips_never_counts_as_coverage(self):
        self.runs.clear()
        for run_id in range(1, 16):
            self.runs.append(self.run_record(run_id))
            self.responses[f"actions/runs/{run_id}/attempts/2/jobs?per_page=100"] = (
                self.attempt(run_id, unchanged=True)
            )
        self.assertIsNone(self.coverage())
        self.assertEqual(self.get.call_count, 16)
        self.runs.append(self.run_record(16))
        self.get.reset_mock()
        self.assertIsNone(self.coverage())
        self.get.assert_called_once_with(self.history)

    def test_rejects_another_trigger_checkout_or_attempt(self):
        for field, other in (
            ("event", "pull_request"),
            ("event", "workflow_dispatch"),
            ("head_branch", "topic"),
            ("path", ".github/workflows/other.yml"),
            ("head_repository", {"id": 4}),
            ("repository", {"id": 3, "full_name": "other/repo"}),
            ("head_sha", "b" * 40),
            ("status", "in_progress"),
            ("conclusion", "cancelled"),
        ):
            with (
                self.subTest(field=field, other=other),
                patch.dict(self.latest, {field: other}),
            ):
                self.assertIsNone(self.coverage())
        for job in self.jobs["jobs"]:
            for field, other in (
                ("run_id", 18),
                ("run_attempt", 1),
                ("head_sha", "f" * 40),
                ("status", "in_progress"),
                ("conclusion", "skipped"),
                ("conclusion", "failure"),
            ):
                with (
                    self.subTest(job=job["name"], field=field),
                    patch.dict(job, {field: other}),
                ):
                    self.assertIsNone(self.coverage())

    def test_requires_successful_native_step_exact_marker_catalog_and_all_suites(self):
        self.assertIsNotNone(self.coverage())
        for job in self.jobs["jobs"]:
            for step in job["steps"]:
                with self.subTest(step=step["name"]):
                    with patch.dict(step, conclusion="failure"):
                        self.assertIsNone(self.coverage())
                    with patch.dict(step, name=step["name"] + " wrong"):
                        self.assertIsNone(self.coverage())

    def test_scheduled_identity_or_checkout_mismatch_fails_before_reuse(self):
        for field, other in (
            ("GITHUB_EVENT_NAME", "push"),
            ("GITHUB_REF", "refs/heads/topic"),
            ("CI_DEFAULT_BRANCH", "topic"),
            ("GITHUB_SHA", "b" * 40),
        ):
            with self.subTest(field=field), patch.dict(self.env, {field: other}):
                self.assertEqual(self.classify(status=1), {})
                self.assertIn("Cannot verify the nightly checkout", self.message)
        self.get.assert_not_called()

    def test_verification_binds_full_catalog_to_scheduled_main(self):
        outputs = self.decision.outputs() | {"tree": self.tree}
        for overrides, env, expected in (
            ({}, {}, 0),
            ({"tla_specs": "Lifecycle"}, {}, 1),
            ({"tla_specs": "Another Lifecycle Third"}, {}, 1),
            ({"tree": "b" * 40}, {}, 1),
            ({}, {"GITHUB_SHA": "b" * 40}, 1),
            ({}, {"GITHUB_REF": "refs/heads/topic"}, 1),
            ({}, {"GITHUB_EVENT_NAME": "pull_request"}, 1),
            ({}, {"CI_DEFAULT_BRANCH": "topic"}, 1),
            (full("", specs=("Another", "Lifecycle")).outputs(), {}, 1),
        ):
            with (
                self.subTest(overrides=overrides, env=env),
                patch.dict(os.environ, self.env | env, clear=True),
                patch.dict(
                    os.environ,
                    CI_DECISION=json.dumps(outputs | overrides),
                    CI_MODEL_RESULT="success",
                ),
                patch.object(ci_changes, "repository_root", return_value=self.root),
                redirect_stderr(io.StringIO()) as error,
            ):
                self.assertEqual(
                    ci_changes.main(["--verify"]), expected, error.getvalue()
                )
                self.assertEqual(bool(error.getvalue()), bool(expected))

    def test_nightly_record_cannot_disable_the_catalog_or_a_conditional_suite(self):
        outputs = self.decision.outputs()
        self.assertTrue(consistent_outputs(outputs))
        self.assertEqual(outputs["tool_groups"], "all")
        for name, value in outputs.items():
            if name.startswith("run_"):
                changed = "false" if value == "true" else "true"
                self.assertFalse(consistent_outputs({**outputs, name: changed}))
        self.assertFalse(consistent_outputs({**outputs, "tla_specs": ""}))
