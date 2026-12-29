"""Local scope decisions that do not require a simulator or a command fixture."""

from contextlib import redirect_stdout
import io
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools import run_tests


def select(*arguments, mr_review=None):
    return run_tests.select(*run_tests.parse(arguments), mr_review_command=mr_review)


class TestSelection(unittest.TestCase):
    def test_last_scope_replaces_names_but_explicit_suites_stay(self):
        with patch.object(run_tests.xcode, "snapshots", return_value=[]):
            for scopes, name, tests, host in (
                (["--all", "CoreTests"], "Stuff-iOS-Tests", ("CoreTests",), False),
                (["CoreTests", "--all"], "Stuff-iOS-FullTests", (), True),
                (["--all", "--snapshots"], "StuffSnapshotTests", (), False),
                (
                    ["UITests", "--everything", "--only", "CoreTests/Suite"],
                    "Stuff-iOS-Tests",
                    ("CoreTests/Suite",),
                    False,
                ),
                (
                    ["--only", "CoreTests/Suite", "--snapshots"],
                    "Stuff-iOS-Tests",
                    ("CoreTests/Suite",),
                    False,
                ),
            ):
                with self.subTest(scopes=scopes):
                    plan = select(*scopes)
                    self.assertEqual(
                        [(s.name, s.identifiers) for s in plan.schemes], [(name, tests)]
                    )
                    self.assertEqual(plan.macros, host)
                    self.assertEqual(bool(plan.checks), host)

    def test_optional_host_must_exist_only_when_selected(self):
        command = ("sample-host-tests",)
        self.assertFalse(
            select("MrReviewHostTests", "--snapshots", mr_review=command).checks
        )
        self.assertEqual(
            select("--snapshots", "MrReviewHostTests", mr_review=command).checks,
            (command,),
        )
        self.assertFalse(
            select("MrReviewHostTests", "--all", "--skip-host-tests").checks
        )
        for arguments, launches in (
            (["--build-artifacts", "build"], 1),
            (["--build-artifacts", "build", "--snapshots"], 0),
            (["--test-artifacts", "build"], 0),
            (["--all", "--skip-host-tests"], 0),
        ):
            with self.subTest(arguments=arguments):
                plan = select(*arguments, mr_review=command)
                self.assertEqual(plan.checks.count(command), launches)
        with self.assertRaisesRegex(ValueError, "does not include"):
            select("MrReviewHostTests")

    def test_file_must_supply_its_own_identifiers_and_fit_the_whole_request(self):
        with (
            tempfile.TemporaryDirectory() as directory,
            patch.object(
                run_tests.xcode, "snapshots", return_value=["ImageSnapshotTests"]
            ),
        ):
            path = Path(directory) / "suites.txt"
            path.write_text("  \n")
            with self.assertRaisesRegex(ValueError, "no test identifiers"):
                select("--only", "CoreTests", "--only-file", str(path))
            path.write_text("ImageSnapshotTests/First\n")
            with self.assertRaisesRegex(ValueError, "one test scheme"):
                select("--only-file", str(path), "CoreTests")
            with self.assertRaisesRegex(ValueError, "only one"):
                select("--only-file", str(path), "--only-file", str(path))


class NativeCleanupTests(unittest.TestCase):
    def test_private_workspace_owner_needs_confirmation_even_on_failure(self):
        with (
            tempfile.TemporaryDirectory() as temporary,
            redirect_stdout(io.StringIO()),
            patch.dict(os.environ, TEST_CONFIRM_SHUTDOWN="1"),
            patch.object(run_tests.xcode, "snapshots", return_value=[]),
            patch.object(run_tests.mr_review, "host_command", return_value=None),
            patch.object(
                run_tests.xcode, "work_directory", return_value=Path(temporary)
            ),
            patch.object(run_tests.native, "run") as run,
        ):
            confirmation = Path(temporary) / ".test-writers-stopped"
            run.side_effect = run_tests.process_group.UnconfirmedStop(143)
            with self.assertRaises(run_tests.process_group.UnconfirmedStop):
                run_tests.main(["--only", "CoreTests/Suite"])
            self.assertFalse(confirmation.exists())
            run.side_effect = None
            run.return_value = 65
            self.assertEqual(run_tests.main(["--only", "CoreTests/Suite"]), 65)
            self.assertTrue(confirmation.is_file())
