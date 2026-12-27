"""Check the Mac web job's real command boundaries and test reports."""

from contextlib import nullcontext
import json
from pathlib import Path
import signal
import subprocess
import tempfile
import unittest
from unittest import mock
from urllib.request import urlopen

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
            mock.patch.object(web_worker, "hydrate") as hydrate,
            mock.patch.object(web_worker, "mosaic_site", return_value=nullcontext({})),
        ):
            web_worker.execute(Path(work), Path(work))
        hydrate.assert_called_once()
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
            npm[:3],
            [
                ("ci",),
                ("run", "check", "--workspaces"),
                ("run", "test:unit", "--workspaces"),
            ],
        )
        self.assertCountEqual(
            [args[:4] for args in npm[3:]],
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

    def test_browser_failure_releases_the_fresh_production_site(self):
        def build(*command):
            nonlocal output
            output = Path(command[command.index("--output") + 1])
            subprocess.run(command, check=True, capture_output=True)

        output = None
        with self.assertRaisesRegex(RuntimeError, "browser failed"):
            with web_worker.mosaic_site(build) as config:
                self.assertFalse(output.is_symlink())
                with urlopen(config["MOSAIC_URL"], timeout=5) as response:
                    html = response.read()
                self.assertEqual(html, (output / "index.html").read_bytes())
                self.assertIn(b'href="/Stuff/subway-tile/tile.svg"', html)
                raise RuntimeError("browser failed")
        self.assertFalse(output.exists())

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

    def test_missing_or_pointer_references_block_rendering(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work).resolve()
            name = "reference.png"
            with mock.patch("subprocess.check_output", return_value=name + "\0"):
                with self.assertRaisesRegex(ValueError, "Missing"):
                    web_worker.hydrate(root, mock.Mock())
                (root / name).write_text("version https://git-lfs.github.com/spec/v1\n")
                with self.assertRaisesRegex(ValueError, "Unhydrated"):
                    web_worker.hydrate(root, mock.Mock())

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
