"""Check the Mac web job's real command boundaries and test reports."""

import json
from pathlib import Path
import signal
import subprocess
import tempfile
import unittest
from unittest import mock

from Tools.CI import web_worker


def browser_report():
    return {
        "config": {"projects": [{"name": "phone"}, {"name": "desktop"}]},
        "suites": [
            {
                "specs": [
                    {
                        "id": "navigation",
                        "tests": [
                            {"projectName": name, "results": [{"status": "passed"}]}
                            for name in ("desktop", "phone")
                        ],
                    }
                ]
            }
        ],
    }


class WebWorkerTests(unittest.TestCase):
    def test_all_workspaces_and_browsers_use_one_install(self):
        workspaces = {
            "stuff-installer-site": {},
            "stuff-flyover-site": {"scripts.test:browser": "playwright test"},
            "stuff-subway-mosaic": {"scripts.test:browser": "playwright test"},
            "@stuff/fourth": {"scripts.test:browser": "playwright test"},
        }
        required = {"node", "python", "uv"}
        commands = []

        def run(root, env, *args, **overrides):
            commands.append(args)
            if args == (*web_worker.NPM, "run", "test:unit", "--workspaces"):
                enabled = {**env, **overrides}["MISE_ENABLE_TOOLS"].split(",")
                self.assertLessEqual(required, set(enabled))
            if path := overrides.get("PLAYWRIGHT_JSON_OUTPUT_FILE"):
                Path(path).write_text(json.dumps(browser_report()))

        with (
            tempfile.TemporaryDirectory() as work,
            mock.patch.object(web_worker, "run", side_effect=run),
            mock.patch(
                "subprocess.check_output", return_value=json.dumps(workspaces)
            ) as packages,
        ):
            web_worker.execute(Path(work), Path(work))
        (installed,) = [
            args[2:] for args in commands if args[:2] == ("mise", "install")
        ]
        self.assertLessEqual(required, set(installed))
        self.assertEqual(
            packages.call_args.args[0],
            [
                *web_worker.NPM,
                "pkg",
                "get",
                "name",
                "scripts.test:browser",
                "--workspaces",
            ],
        )
        npm = [args[4:] for args in commands if args[:4] == web_worker.NPM]
        self.assertEqual(
            npm[:4],
            [
                ("ci",),
                ("run", "setup:browser", "--workspaces", "--if-present"),
                ("run", "check", "--workspaces"),
                ("run", "test:unit", "--workspaces"),
            ],
        )
        self.assertCountEqual(
            [args[:4] for args in npm[4:]],
            [
                ("run", "test:browser", "--workspace", name)
                for name, metadata in workspaces.items()
                if "scripts.test:browser" in metadata
            ],
        )
        self.assertEqual(
            commands.count(
                ("bash", "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh")
            ),
            1,
        )

    def test_missing_all_skipped_repeated_or_failed_project_is_an_error(self):
        web_worker.verify_browsers(browser_report())
        for change in ("missing", "skipped", "duplicate", "retry", "failed", "error"):
            report = browser_report()
            tests = report["suites"][0]["specs"][0]["tests"]
            if change == "missing":
                tests.pop()
            elif change == "duplicate":
                tests.append(tests[0])
            elif change == "retry":
                tests[0]["results"][0]["retry"] = 1
            elif change == "error":
                report["errors"] = ["server failed"]
            else:
                tests[0]["results"][0]["status"] = change
            with self.subTest(change=change), self.assertRaises(ValueError):
                web_worker.verify_browsers(report)

    def test_setup_counts_against_the_timeout(self):
        with (
            mock.patch("time.time", return_value=2000),
            mock.patch("signal.setitimer") as timer,
        ):
            with self.assertRaises(TimeoutError), web_worker.wall_budget(200):
                self.fail("expired run started")
            with web_worker.wall_budget(500):
                self.assertEqual(timer.call_args.args[1], 300)
            self.assertEqual(timer.call_args.args[1], 0)

    def test_child_failure_stops_the_whole_process_group(self):
        for status in (TimeoutError(), 23):
            with (
                self.subTest(status=status),
                mock.patch("subprocess.Popen") as popen,
                mock.patch("os.killpg") as kill,
            ):
                child = popen.return_value
                child.wait.side_effect = [status, -9]
                with self.assertRaises(
                    TimeoutError
                    if isinstance(status, TimeoutError)
                    else subprocess.CalledProcessError
                ):
                    web_worker.run(Path.cwd(), {}, "npm", "ci")
                self.assertTrue(popen.call_args.kwargs["start_new_session"])
                kill.assert_called_once_with(child.pid, signal.SIGKILL)
                self.assertEqual(child.wait.call_count, 2)
