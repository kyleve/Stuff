"""Exercise the scheduled full gate against offline CircleCI responses."""

from contextlib import redirect_stderr, redirect_stdout
import io
import json
import os
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch
from urllib.error import HTTPError

from Tools.Tests.Fixtures.circleci_distribution_fixtures import (
    DEFINITION,
    PIPELINE,
    PROJECT,
    WORKFLOW,
    CircleCIServer,
    setup_workflow,
)
from Tools.CI.Sources import ci_nightly_native
from Tools.repository import repository_root


SHA = "a" * 40
URL = "https://github.com/fixture/Stuff"


class NightlyServer(CircleCIServer):
    def __init__(self):
        super().__init__()
        self.values = {
            "pipeline.id": PIPELINE,
            "pipeline.project.slug": PROJECT,
            "pipeline.event.name": "api",
            "pipeline.git.repo_url": URL,
            "pipeline.git.branch": "main",
            "pipeline.git.revision": SHA,
            "pipeline.config.repository.url": URL,
            "pipeline.config.file_path": ".circleci/config.yml",
            "pipeline.config.ref": "refs/heads/main",
            "pipeline.config.sha": SHA,
        }
        self.workflows[0]["name"] = "iOS CI"
        self.workflows.append(setup_workflow("success"))
        builder, units, snapshots, verifier = [
            f"0992afbb-abdb-459b-b528-{index:012x}" for index in range(4)
        ]
        self.jobs = [
            {
                "name": name,
                "status": "success",
                "id": job_id,
                "dependencies": parents,
                "requires": {parent: ["success"] for parent in parents},
            }
            for job_id, name, parents in (
                (builder, "Build iOS Tests", []),
                (units, "Build & Test (iOS)", [builder]),
                (snapshots, "Snapshot Tests (iOS)", [builder]),
                (verifier, "Verify iOS coverage", [units, snapshots]),
            )
        ]

    def __call__(self, request):
        if request.full_url.endswith(f"pipeline/{PIPELINE}/values"):
            self.requests.append(request)
            return self.values
        return super().__call__(request)


class NightlyNativeTests(unittest.TestCase):
    def setUp(self):
        self.env = {
            "GITHUB_EVENT_NAME": "schedule",
            "CI_DEFAULT_BRANCH": "main",
            "GITHUB_REF": "refs/heads/main",
            "GITHUB_REPOSITORY": "fixture/Stuff",
            "GITHUB_SHA": SHA,
            "CIRCLECI_PROJECT_SLUG": PROJECT,
            "CIRCLECI_PIPELINE_DEFINITION_ID": DEFINITION,
            "CIRCLECI_TOKEN": "private-token",
        }
        self.server = NightlyServer()

    def command(self, *, transport=None, sleep=None):
        output, errors = io.StringIO(), io.StringIO()
        # A single simulated two-hour gap makes even a stuck poll terminate.
        with (
            patch.dict(os.environ, self.env, clear=True),
            patch.object(subprocess, "check_output", return_value=SHA) as git,
            redirect_stdout(output),
            redirect_stderr(errors),
        ):
            code = ci_nightly_native.main(
                transport=transport or self.server,
                clock=Mock(side_effect=[0, 0, 15, 7200]),
                sleep=sleep or Mock(),
            )
        if git.called:
            self.assertEqual(git.call_args.kwargs["env"], {})
        self.assertNotIn("private-token", output.getvalue() + errors.getvalue())
        return code, output.getvalue(), errors.getvalue()

    def test_only_full_gate_and_one_successful_workflow_are_requested(self):
        with tempfile.NamedTemporaryFile() as result:
            self.env["GITHUB_OUTPUT"] = result.name
            code, output, errors = self.command()
            self.assertEqual(code, 0, errors)
            self.assertEqual(result.read().decode(), f"pipeline_id={PIPELINE}\n")
        self.assertIn(f"pipeline/{PIPELINE}", output)
        self.assertIn(f"workflow/{WORKFLOW}", output)
        self.assertIn(SHA, output)
        self.assertEqual(errors, "")
        requests = self.server.requests
        self.assertEqual([r.method for r in requests], ["POST"] + ["GET"] * 4)
        self.assertEqual(
            json.loads(requests[0].data),
            {
                "definition_id": DEFINITION,
                "checkout": {"branch": "main"},
                "config": {"branch": "main"},
                "parameters": {"manual_full_gate": "true"},
            },
        )

    def test_rejects_untrusted_trigger_or_wrong_checkout_before_post(self):
        for key, value in (
            ("GITHUB_EVENT_NAME", "pull_request"),
            ("GITHUB_EVENT_NAME", "workflow_dispatch"),
            ("GITHUB_REF", "refs/heads/topic"),
            ("CI_DEFAULT_BRANCH", "topic"),
            ("GITHUB_SHA", "b" * 40),
            ("CIRCLECI_PIPELINE_DEFINITION_ID", "broken"),
            ("CIRCLECI_TOKEN", ""),
        ):
            with self.subTest(key=key), patch.dict(self.env, {key: value}):
                self.assertEqual(self.command()[0], 1)
                self.assertEqual(self.server.requests, [])

    def test_retry_only_discovery_then_verify_all_pages_of_workers(self):
        error = HTTPError(
            "https://private-token", 404, "private-token", {}, io.BytesIO()
        )
        self.addCleanup(error.close)

        def transport(request):
            if request.full_url.endswith(f"pipeline/{PIPELINE}") and not error.closed:
                raise error
            if request.full_url.endswith(f"workflow/{WORKFLOW}/job"):
                return {"items": self.server.jobs[:2], "next_page_token": "next"}
            if request.full_url.endswith(f"workflow/{WORKFLOW}/job?page-token=next"):
                return {"items": self.server.jobs[2:]}
            return self.server(request)

        sleep = Mock()
        code, _, errors = self.command(transport=transport, sleep=sleep)
        self.assertEqual(code, 0, errors)
        self.assertTrue(error.closed)
        sleep.assert_called_once_with(15)
        self.assertEqual(sum(r.method == "POST" for r in self.server.requests), 1)

    def test_module_exit_for_ineligible_event(self):
        result = subprocess.run(
            [sys.executable, "-m", "Tools.CI.Sources.ci_nightly_native"],
            cwd=repository_root(__file__),
            env={"GITHUB_SHA": SHA, "GITHUB_EVENT_NAME": "pull_request"},
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, 1)
        self.assertEqual(result.stdout, "")
        self.assertIn("scheduled main checkout", result.stderr)

    def test_moved_main_or_other_pipeline_cannot_supply_full_proof(self):
        for field in self.server.values.copy():
            with (
                self.subTest(field=field),
                patch.dict(self.server.values, {field: "b" * 40}),
            ):
                code, _, errors = self.command()
                self.assertEqual(code, 1)
                self.assertIn("did not match scheduled main", errors)

    def test_rejects_failed_ambiguous_or_missing_setup_and_native_runs(self):
        native, setup = self.server.workflows
        for workflows in (
            [setup_workflow("failed")],
            [native, setup_workflow("canceled")],
            [native, {**setup, "pipeline_id": DEFINITION}],
            [native],
            [native, native, setup],
            [{**native, "status": "failed"}, setup],
            [{**native, "pipeline_id": DEFINITION}, setup],
        ):
            with self.subTest(workflows=workflows):
                self.server.workflows = workflows
                sleep = Mock()
                code, _, errors = self.command(sleep=sleep)
                self.assertEqual(code, 1)
                self.assertIn("setup and the iOS workflow", errors)
                sleep.assert_not_called()

    def test_wrong_pipeline_cannot_be_used_for_the_trigger(self):
        self.server.pipeline["id"] = DEFINITION
        self.assertEqual(self.command()[0], 1)

    def test_failed_partial_or_duplicate_jobs_do_not_qualify(self):
        first, *rest = self.server.jobs
        for jobs in (
            rest,
            [first, *rest[:-1]],
            [first, *rest[:-1], {**rest[-1], "dependencies": [first["id"]]}],
            [first, *rest[:-1], {**rest[-1], "status": "failed"}],
            [first, first, *rest],
            [{**first, "status": "failed"}, *rest],
            [{**first, "id": rest[0]["id"]}, *rest],
            [{**first, "name": "Validation skipped"}, *rest],
        ):
            with self.subTest(jobs=jobs):
                self.server.jobs = jobs
                code, _, errors = self.command()
                self.assertEqual(code, 1)
                self.assertIn("native workers", errors)

    def test_stalled_workflow_times_out_without_retriggering(self):
        self.server.workflows[0]["status"] = "running"
        sleep = Mock()
        code, _, errors = self.command(sleep=sleep)
        self.assertEqual(code, 1)
        self.assertIn("timed out", errors)
        self.assertEqual(sleep.call_count, 2)
        self.assertEqual(sum(r.method == "POST" for r in self.server.requests), 1)

    def test_post_error_does_not_expose_credentials_or_retry(self):
        error = HTTPError(
            "https://private-token", 403, "private-token", {}, io.BytesIO()
        )
        transport = Mock(side_effect=error)
        code, _, errors = self.command(transport=transport)
        self.assertEqual(code, 1)
        self.assertIn("HTTP 403", errors)
        transport.assert_called_once()
        self.assertTrue(error.closed)
