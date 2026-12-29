import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from Tools.Flyover.flyover_export import ExportRequest, build_environment, export_atlas
from Tools.Flyover.flyover_apps import FlyoverApp
from Tools.Flyover.Tests.Support.flyover_test_support import (
    create_flyover_artifact,
    write_capture,
    write_viewer,
)

APP = FlyoverApp("example", "Example", "ExampleSnapshotTests/Atlas/record()")
METADATA = {"FLYOVER_EXPORT_COMMIT": "abc123", "FLYOVER_EXPORT_DIRTY": "false"}


class FlyoverExportTests(unittest.TestCase):
    def test_capture_validation_and_publication_order(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            destination = root / "atlas"
            events = []

            def run(arguments, *, check, cwd=None, env=None):
                self.assertTrue(check)
                if env is None:
                    events.append("build")
                    write_viewer(Path(arguments[1]))
                else:
                    events.append("capture")
                    self.assertEqual(cwd, root)
                    self.assertEqual(arguments[-1], APP.test_identifier)
                    self.assertEqual(env["FLYOVER_EXPORT_PROFILES"], "phone-light")
                    self.assertFalse(destination.exists())
                    write_capture(
                        Path(env["FLYOVER_EXPORT_DIRECTORY"]),
                        app_id=APP.app_id,
                        profiles=("phone-light",),
                    )

            with (
                patch.dict(os.environ, {"FLYOVER_WEB_BUILD_RUNNER": "build"}),
                patch(
                    "Tools.Flyover.flyover_export.xcode.snapshots",
                    return_value=["ExampleSnapshotTests"],
                ),
                patch(
                    "Tools.Flyover.flyover_export.build_environment",
                    return_value=METADATA,
                ),
                patch("Tools.Flyover.flyover_export.run", side_effect=run),
            ):
                export_atlas(
                    ExportRequest(destination, ("phone-light",), APP), root, viewer=True
                )
            self.assertEqual(events, ["capture", "build"])
            self.assertTrue((destination / "manifest.json").is_file())
            self.assertEqual(list(root.iterdir()), [destination])

    def test_capture_and_validation_failures_preserve_previous_artifact(self):
        for phase in ("capture", "validation", "empty", "wrong-app", "wrong-profiles"):
            with self.subTest(phase=phase), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                destination = create_flyover_artifact(root / "atlas")
                (destination / "retained").write_text("old")

                def run(arguments, *, check, cwd=None, env=None):
                    self.assertTrue(check)
                    if env is None:
                        self.fail(
                            "a missing or invalid capture must stop before the viewer"
                        )
                    elif phase == "capture":
                        raise subprocess.CalledProcessError(19, arguments)
                    elif phase == "validation":
                        (
                            Path(env["FLYOVER_EXPORT_DIRECTORY"]) / "manifest.json"
                        ).write_text("{}")
                    elif phase.startswith("wrong-"):
                        write_capture(
                            Path(env["FLYOVER_EXPORT_DIRECTORY"]),
                            app_id="other" if phase == "wrong-app" else APP.app_id,
                            profiles=("phone-dark",)
                            if phase == "wrong-profiles"
                            else ("phone-light",),
                        )

                with (
                    patch.dict(os.environ, {"FLYOVER_WEB_BUILD_RUNNER": "build"}),
                    patch(
                        "Tools.Flyover.flyover_export.xcode.snapshots",
                        return_value=["ExampleSnapshotTests"],
                    ),
                    patch(
                        "Tools.Flyover.flyover_export.build_environment",
                        return_value=METADATA,
                    ),
                    patch(
                        "Tools.Flyover.flyover_export.run", side_effect=run
                    ) as runner,
                ):
                    with self.assertRaises((ValueError, subprocess.CalledProcessError)):
                        export_atlas(
                            ExportRequest(destination, ("phone-light",), APP),
                            root,
                            viewer=True,
                        )
                runner.assert_called_once()
                self.assertEqual((destination / "retained").read_text(), "old")
                self.assertEqual(list(root.iterdir()), [destination])

    def test_git_failure_is_not_a_clean_tree(self):
        result = subprocess.CompletedProcess([], 71, stdout="")
        with patch("Tools.Flyover.flyover_export.subprocess.run", return_value=result):
            with self.assertRaisesRegex(
                ValueError, "could not read the Git working-tree status"
            ):
                build_environment(Path("/workspace"), Path("/output"))

    def test_existing_output_is_excluded_from_dirty_metadata(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            output = root / "generated"
            output.mkdir()
            result = subprocess.CompletedProcess([], 0, stdout="")
            with (
                patch.dict(os.environ, {"FLYOVER_XCODE_VERSION_OVERRIDE": "Tests"}),
                patch(
                    "Tools.Flyover.flyover_export.subprocess.run", return_value=result
                ) as run,
            ):
                environment = build_environment(root, output)
            self.assertEqual(environment["FLYOVER_EXPORT_DIRTY"], "false")
            self.assertIn(
                ":(exclude,top,literal)generated", run.call_args_list[0].args[0]
            )
