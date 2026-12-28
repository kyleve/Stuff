"""Check the Mac web job's real command boundaries and test reports."""

from contextlib import contextmanager
import json
import os
from pathlib import Path
import select
import subprocess
import sys
import tempfile
import time
from textwrap import dedent
import unittest
from unittest import mock

from Tools.CI import web_worker


def browser_case(project, status="passed"):
    return {
        "projectName": "",
        "projectId": project,
        "status": "skipped" if status == "skipped" else "expected",
        "results": [{"status": status, "retry": 0, "errors": []}],
    }


def browser_report():
    # Two unnamed projects, with a legitimate skip alongside a passing case.
    navigation = {"id": "navigation", "tests": [browser_case(""), browser_case("1")]}
    touch = {"id": "touch", "tests": [browser_case("", "skipped")]}
    return {
        "config": {"projects": [{"name": "", "id": ""}, {"name": "", "id": "1"}]},
        "errors": [],
        "suites": [{"specs": [navigation], "suites": [{"specs": [touch]}]}],
    }


def workspace(name, command="playwright test"):
    return {
        "location": f"Web/{name}",
        "name": name,
        "scripts": {"test:browser": command},
    }


class WebWorkerTests(unittest.TestCase):
    def test_all_workspaces_and_browsers_use_one_install(self):
        packages = [
            {"location": "Web/InstallerKit", "name": "library"},
            workspace("viewer"),
            workspace("editor"),
            workspace("@stuff/fourth"),
        ]
        commands = []

        def run(root, env, deadline, *args, capture=False, **overrides):
            commands.append(args)
            if args == (*web_worker.NPM, "query", ".workspace"):
                self.assertTrue(capture)
                return json.dumps(packages)
            if args == (*web_worker.NPM, "run", "test:unit", "--workspaces"):
                enabled = env["MISE_ENABLE_TOOLS"].split(",")
                self.assertLessEqual({"node", "python", "uv"}, set(enabled))
            if report := overrides.get("PLAYWRIGHT_JSON_OUTPUT_FILE"):
                self.assertEqual(env["CI"], "true")
                self.assertIn("--forbid-only", args)
                self.assertIn("--reporter=line,json", args)
                self.assertIn("--workers=2", args)
                self.assertIn(f"--output={Path(report).with_suffix('')}-results", args)
                Path(report).write_text(json.dumps(browser_report()))

        with (
            tempfile.TemporaryDirectory() as work,
            mock.patch.object(web_worker, "run", side_effect=run),
        ):
            output = Path(work)
            web_worker.execute(output, output, time.monotonic() + 60)
            self.assertEqual(
                {path.name for path in output.iterdir()},
                {"viewer.json", "editor.json", "@stuff-fourth.json"},
            )
        (installed,) = [
            args[2:] for args in commands if args[:2] == ("mise", "install")
        ]
        self.assertLessEqual({"node", "python", "uv"}, set(installed))
        npm = [args[4:] for args in commands if args[:4] == web_worker.NPM]
        self.assertEqual(
            npm[:5],
            [
                ("ci",),
                ("query", ".workspace"),
                ("run", "setup:browser", "--workspaces", "--if-present"),
                ("run", "check", "--workspaces"),
                ("run", "test:unit", "--workspaces"),
            ],
        )
        self.assertCountEqual(
            [args[:4] for args in npm[5:]],
            [
                ("run", "test:browser", "--workspace", name)
                for name in ("viewer", "editor", "@stuff/fourth")
            ],
        )
        self.assertEqual(
            commands.count(
                ("bash", "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh")
            ),
            1,
        )

    def test_one_passing_workspace_cannot_hide_a_missing_script(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work)
            other = workspace("other")
            (root / "Web/WithTests/tests/browser").mkdir(parents=True)
            (root / "Web/WithConfig").mkdir()
            (root / "Web/WithConfig/playwright.config.ts").touch()
            for name in ("WithTests", "WithConfig"):
                editor = {"name": name, "location": f"Web/{name}"}
                with (
                    self.subTest(workspace=name),
                    self.assertRaisesRegex(ValueError, f"{name} needs a test:browser"),
                ):
                    web_worker.browser_workspaces(root, [other, editor])
            with self.assertRaisesRegex(ValueError, "needs a test:browser"):
                web_worker.browser_workspaces(root, [other, workspace("blank", "  ")])
            with self.assertRaisesRegex(ValueError, "No browser"):
                web_worker.browser_workspaces(root, [])

    def test_scoped_workspace_names_cannot_share_a_report(self):
        with self.assertRaisesRegex(ValueError, "collide"):
            web_worker.browser_workspaces(
                Path.cwd(), [workspace("@a/b-c"), workspace("@a-b/c")]
            )

    def test_every_project_id_needs_its_own_pass(self):
        report = browser_report()
        web_worker.verify_browsers(report)
        projects = report["config"]["projects"]
        with self.assertRaises(ValueError):
            web_worker.verify_browsers(
                dict(report, config={"projects": [*projects, projects[0]]})
            )
        cases = report["suites"][0]["specs"][0]["tests"]
        cases.pop()
        with self.assertRaises(ValueError):
            web_worker.verify_browsers(report)
        cases.append(browser_case("1", "skipped"))
        with self.assertRaises(ValueError):
            web_worker.verify_browsers(report)

    def test_passing_projects_do_not_excuse_bad_cases_or_report_errors(self):
        report = browser_report()
        touch = report["suites"][0]["suites"][0]["specs"][0]
        passed = browser_case("")
        attempt = passed["results"][0]
        for cases in (
            [passed, passed],
            [browser_case("", "failed")],
            [dict(passed, status="unexpected")],
            [dict(passed, results=[{"status": "passed"}])],
            [dict(passed, results=[dict(attempt, errors=["render failed"])])],
            [dict(passed, results=[dict(attempt, retry=1)])],
            [dict(passed, results=[attempt, dict(attempt, status="failed")])],
        ):
            touch["tests"] = cases
            with self.subTest(cases=cases), self.assertRaises(ValueError):
                web_worker.verify_browsers(report)
        with self.assertRaises(ValueError):
            web_worker.verify_browsers(dict(browser_report(), errors=["server failed"]))

    def test_checkout_time_counts_and_expired_commands_do_not_start(self):
        with (
            mock.patch("time.time", return_value=2000),
            mock.patch("time.monotonic", return_value=100) as clock,
        ):
            for start in (200, 2001):
                with self.assertRaises(TimeoutError):
                    web_worker.job_deadline(start)
            deadline = web_worker.job_deadline(500)
            self.assertEqual(deadline, 400)
            clock.return_value = deadline
            with mock.patch.object(web_worker.process_group, "child") as child:
                with self.assertRaises(TimeoutError):
                    web_worker.run(Path.cwd(), {}, deadline, "npm", "ci")
                child.assert_not_called()

    def test_discovery_cannot_return_results_after_the_cleanup_deadline(self):
        @contextmanager
        def finish_late(*args, **kwargs):
            process = mock.Mock(returncode=0)
            process.communicate.return_value = ("[]", None)
            clock.return_value = 103
            yield process
            process.communicate.assert_called_once_with(timeout=7)
            clock.return_value = 110

        with (
            mock.patch("time.monotonic", return_value=100) as clock,
            mock.patch.object(web_worker.process_group, "child", finish_late),
            self.assertRaises(TimeoutError),
        ):
            web_worker.run(
                Path.cwd(), {}, 110, "npm", "query", ".workspace", capture=True
            )

    def test_failed_discovery_cannot_return_a_workspace_list(self):
        script = f"print({json.dumps([workspace('editor')])!r}); raise SystemExit(23)"
        with self.assertRaises(subprocess.CalledProcessError) as failed:
            web_worker.run(
                Path.cwd(),
                {},
                time.monotonic() + 15,
                sys.executable,
                "-c",
                script,
                capture=True,
            )
        self.assertEqual(failed.exception.returncode, 23)

    def test_cancellation_gives_a_nested_owner_time_to_stop_its_server(self):
        # The command under test owns its own session, like a preview in the
        # Flyover shell suite. Give it slightly longer than the default grace
        # so two identical timeouts would reliably strand the server.
        preview = """from Tools import process_group
process_group.run(["/bin/bash", "-c", "trap '' TERM; echo $$; exec sleep 10"], grace=2.5)
"""
        worker = dedent(f"""
            import os, sys, time
            from pathlib import Path
            from Tools.CI.web_worker import run
            run(Path.cwd(), os.environ, time.monotonic() + 15, sys.executable, "-c", {preview!r})
        """)
        with subprocess.Popen(
            [sys.executable, "-B", "-c", worker],
            cwd=web_worker.repository_root(__file__),
            stdout=subprocess.PIPE,
            text=True,
        ) as process:
            self.assertTrue(select.select([process.stdout], [], [], 5)[0])
            server = int(process.stdout.readline())
            process.terminate()
            self.assertEqual(process.wait(timeout=10), 143)
            with self.assertRaises(ProcessLookupError):
                os.kill(server, 0)
