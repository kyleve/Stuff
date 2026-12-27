"""Exercise one shared Mac with the external build and test commands replaced."""

from contextlib import redirect_stderr, redirect_stdout
from datetime import datetime
import io
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from Tools.Flyover.Tests.Support.flyover_release_fixtures import WHERE, REVIEW
from Tools.Flyover.flyover_ci import build
from Tools.process_group import UnconfirmedStop
from Tools.Flyover.Tests.Support.flyover_bundle_support import SHA
from Tools.Flyover.Tests.Support.flyover_test_support import (
    write_capture,
    write_manifest,
)


class FlyoverCITests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.output = Path(temporary.name) / "artifacts"
        self.snapshots = self.stub(
            "flyover_export.xcode.snapshots", return_value=["WhereTests", "ReviewTests"]
        )
        self.stub("flyover_ci.load_apps", return_value=(WHERE, REVIEW))
        self.stub(
            "flyover_ci.build_environment",
            return_value={
                "FLYOVER_EXPORT_COMMIT": SHA,
                "FLYOVER_EXPORT_DIRTY": "false",
            },
        )
        self.actions = {"where": [], "mrreview": []}
        self.calls = []
        self.times = []
        self.stub("flyover_export.run", side_effect=self.run_test)

    def stub(self, name, **kwargs):
        replacement = patch(f"Tools.Flyover.{name}", **kwargs)
        self.addCleanup(replacement.stop)
        return replacement.start()

    def run_test(self, command, *, cwd, env, check):
        self.assertTrue(check)
        root = Path(env["FLYOVER_EXPORT_DIRECTORY"])
        self.assertTrue(root.is_absolute())
        self.times.append(env["FLYOVER_EXPORT_GENERATED_AT"])
        self.assertFalse(list(root.iterdir()))
        self.assertIn("--prepared", command)
        app = WHERE if WHERE.test_identifier in command else REVIEW
        self.assertIn(app.test_identifier, command)
        self.calls.append(app.app_id)
        actions = self.actions[app.app_id]
        action = actions.pop(0) if actions else "success"
        if action not in ("failed", "empty"):
            manifest = write_capture(root, app_id=app.app_id, commit=SHA)
            if action == "invalid":
                manifest["images"][0]["pointWidth"] = 10**350
                write_manifest(root, manifest)
        if action in ("failed", "failed-after-writing"):
            raise subprocess.CalledProcessError(1, command)
        if action == "packaging":
            # Fail exclusive creation after a successful recording.
            (root.parent / "capture.zip").write_bytes(b"partial")

    def record(self, output, sha=SHA):
        self.logs = io.StringIO()
        with redirect_stdout(self.logs), redirect_stderr(self.logs):
            build(output, sha)

    def test_checkout_mismatch_stops_before_capture(self):
        with self.assertRaisesRegex(ValueError, "checkout differs"):
            self.record(self.output, "b" * 40)
        self.assertFalse(self.calls)
        self.assertFalse(self.output.exists())

    def test_only_a_failed_test_retries_in_fresh_staging(self):
        self.actions["mrreview"] = ["failed", "failed-after-writing"]
        self.stub("flyover_export.datetime").now.side_effect = [
            datetime(2026, 12, 26, 12, minute) for minute in range(4)
        ]
        self.record(Path(os.path.relpath(self.output)))
        self.assertEqual(self.times[-1], "2026-12-26T12:03:00Z")
        self.assertEqual(self.calls, ["where", "mrreview", "mrreview", "mrreview"])
        self.assertEqual(len(list(self.output.glob("*/capture.zip"))), 2)

    def test_unconfirmed_shutdown_keeps_staging_and_stops_the_worker(self):
        run = self.stub("flyover_export.run", side_effect=UnconfirmedStop(143))
        with self.assertRaises(UnconfirmedStop):
            self.record(self.output)
        run.assert_called_once()
        staging = Path(run.call_args.kwargs["env"]["FLYOVER_EXPORT_DIRECTORY"])
        self.assertTrue(staging.is_dir())
        self.assertIn(str(staging.parent), self.logs.getvalue())
        self.assertFalse(list(self.output.iterdir()))

    def test_failed_app_never_exposes_a_partial_archive_or_stops_a_sibling(self):
        for actions in (["failed"] * 3, ["empty"], ["invalid"], ["packaging"]):
            with self.subTest(actions=actions):
                self.calls.clear()
                self.actions["where"] = actions.copy()
                output = self.output / actions[0]
                self.record(output)
                self.assertIn("Failed Flyover capture for where", self.logs.getvalue())
                self.assertEqual(self.calls, ["where"] * len(actions) + ["mrreview"])
                self.assertEqual(
                    list(output.rglob("*.zip")), [output / "mrreview/capture.zip"]
                )

    def test_unregistered_bundle_never_starts_a_hosted_attempt(self):
        self.snapshots.return_value = ["ReviewTests"]
        self.record(self.output)
        self.assertIn("WhereTests is not a snapshot bundle", self.logs.getvalue())
        self.assertEqual(self.calls, ["mrreview"])

    def test_no_valid_captures_fails_the_worker(self):
        self.actions = {"where": ["empty"], "mrreview": ["empty"]}
        with self.assertRaisesRegex(ValueError, "No Flyover recording"):
            self.record(self.output)
