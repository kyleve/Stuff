"""Exercise the inventory gate against a real PR diff and snapshot plan."""

import json
import os
import shutil
import subprocess
import tempfile
import unittest

from Tools.repository import repository_root

from Tools.Tests.Support.git_repository import GitRepository


ROOT = repository_root(__file__)
GATE = ".circleci/validate_snapshot_inventory.sh"
SOURCE = "Module/SnapshotTests/Nested/ExampleTests.swift"
SHARED = "Module/Tests/Support/Shared Fixture.swift"
UNIT = "Module/Tests/Support/UnitFixture.swift"
SUITE = "ModuleSnapshotTests/ExampleTests"


class SnapshotInventoryTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="snapshot inventory ")
        self.addCleanup(temporary.cleanup)
        self.repo = GitRepository(temporary.name)
        self.workdir = self.repo.root / "test-output-ios"
        self.workdir.mkdir()
        for name in (
            GATE,
            "snapshot-shards",
            "Tools/Testing/Sources/native_graph.py",
            "Tools/Testing/Sources/snapshot_shards.py",
            "Tools/Testing/Sources/test_selection.py",
            "Tools/CI/Sources/ci_paths.py",
        ):
            shutil.copy(ROOT / name, self.repo.root / name)
        self.repo.write(".gitignore", "test-output-ios/\n__pycache__/\n")
        self.repo.write(
            "Tests/Project.swift",
            'unitTests(name: "ModuleTests", sources: .paths(["//Module/Tests/**"])),\n'
            'unitTests(name: "ModuleSnapshotTests", sources: .paths([\n'
            '    "//Module/SnapshotTests/**",\n'
            f'    "//{SHARED}",\n'
            "])),\n",
        )
        self.repo.write("Workspace.swift", "// Aggregate schemes")
        self.repo.write(
            "Tuist/ProjectDescriptionHelpers/TestSuites.swift", "// Test membership"
        )
        self.repo.write(SOURCE, "struct ExampleTests {}\n")
        self.repo.write(SHARED, "struct SharedFixture {}\n")
        self.repo.write(UNIT, "struct UnitFixture {}\n")
        self.repo.write(
            ".circleci/snapshot-shards.json",
            json.dumps(
                {"formatVersion": 1, "shards": [{"index": 0, "suites": [SUITE]}]}
            ),
        )
        self.repo.write(
            "test",
            "#!/bin/sh\n"
            'printf "%s\\n" "$@" > "$TEST_WORKDIR/test-arguments"\n'
            'if [ "$ENUMERATION_STATUS" -ne 0 ]; then exit "$ENUMERATION_STATUS"; fi\n'
            'printf "%s\\n" "$ENUMERATED_SUITE" > "$TEST_WORKDIR/suites.txt"\n',
        )
        (self.repo.root / "test").chmod(0o755)
        self.repo.git("update-ref", "refs/remotes/origin/main", self.repo.commit())

    def change(self, path):
        with (self.repo.root / path).open("a") as output:
            output.write("\n")
        self.repo.commit()

    def validate(self, suite=SUITE, status=0, query=False, **overrides):
        return subprocess.run(
            ["bash", GATE, *(["--needed"] if query else [])],
            cwd=self.repo.root,
            env={
                **os.environ,
                "TEST_WORKDIR": str(self.workdir),
                "CIRCLE_WORKING_DIRECTORY": str(self.repo.root),
                "ENUMERATED_SUITE": suite,
                "ENUMERATION_STATUS": str(status),
                "CI_EVENT": "pull_request",
                "CI_VALIDATION_SCOPE": "candidate",
                "CI_HEAD_SHA": self.repo.git("rev-parse", "HEAD"),
                "CI_BASE_SHA": self.repo.git("rev-parse", "origin/main"),
                **overrides,
            },
            capture_output=True,
            text=True,
        )

    def test_builder_can_query_the_same_gate_without_a_simulator(self):
        self.change(".circleci/continue.yml")
        self.assertEqual(self.validate(query=True).stdout, "no\n")
        self.assertEqual(self.validate(query=True, CI_EVENT="push").stdout, "yes\n")
        self.change(SOURCE)
        self.assertEqual(self.validate(query=True).stdout, "yes\n")
        self.assertFalse((self.workdir / "test-arguments").exists())

    def test_enumeration_command_reads_only_committed_changes_from_its_own_checkout(
        self,
    ):
        def query(*args):
            return subprocess.run(
                [str(self.repo.root / "snapshot-shards"), "needs-enumeration", *args],
                cwd=self.workdir,
                env={**os.environ, "PATH": os.defpath},
                text=True,
                capture_output=True,
            )

        help_text = query("--help")
        self.assertEqual(help_text.returncode, 0, help_text.stderr)
        self.assertIn("--base", help_text.stdout)
        self.repo.write(SHARED, "struct AnotherFixture {}\n")
        for expected in ("no", "yes"):
            result = query("--base", "origin/main")
            self.assertEqual((result.returncode, result.stderr), (0, ""))
            self.assertEqual(result.stdout, expected + "\n")
            if expected == "no":
                self.repo.commit()
        self.assertFalse((self.workdir / "test-arguments").exists())

    def test_unrelated_change_skips_xcode(self):
        self.change(".circleci/continue.yml")
        self.change(UNIT)
        self.assertEqual(self.validate(query=True).stdout, "no\n")
        result = self.validate(status=13)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse((self.workdir / "test-arguments").exists())

    def test_shared_support_can_add_a_suite_outside_the_snapshot_directory(self):
        self.repo.write(SHARED, "struct UnplannedTests { @Test func added() {} }\n")
        self.repo.commit()
        self.assertEqual(self.validate(query=True).stdout, "yes\n")
        result = self.validate(suite=SUITE + "\nModuleSnapshotTests/UnplannedTests")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "plan omits ['ModuleSnapshotTests/UnplannedTests']", result.stderr
        )

    def test_shared_source_renames_and_deletions_require_enumeration(self):
        moved = "Module/Tests/Support/Moved.swift"
        for args in (("mv", SHARED, moved), ("mv", moved, SHARED), ("rm", SHARED)):
            with self.subTest(args=args):
                self.repo.git("update-ref", "refs/remotes/origin/main", "HEAD")
                self.repo.git(*args)
                self.repo.commit()
                self.assertEqual(self.validate(query=True).stdout, "yes\n")

    def test_unreadable_source_list_cannot_skip_enumeration(self):
        self.change(UNIT)
        self.repo.write("Tests/Project.swift", "let targets = dynamicTargets()\n")
        self.assertEqual(self.validate(query=True).stdout, "yes\n")
        self.assertEqual(self.validate(status=13).returncode, 13)

    def test_moving_main_cannot_hide_a_change_or_a_missing_base(self):
        base = self.repo.git("rev-parse", "HEAD")
        self.change(SOURCE)
        self.repo.git("update-ref", "refs/remotes/origin/main", "HEAD")
        for overrides in (
            {"CI_BASE_SHA": base},
            {"CI_BASE_SHA": "a" * 40},
            {"CI_HEAD_SHA": base},
            {"CI_VALIDATION_SCOPE": "full"},
            {"CI_EVENT": "push"},
        ):
            with self.subTest(overrides=overrides):
                self.assertEqual(self.validate(status=13, **overrides).returncode, 13)

    def test_changed_gate_project_and_snapshot_sources_enumerate_the_whole_scheme(self):
        for path in (
            GATE,
            "Tools/repository.py",
            "Tools/Testing/Sources/native_graph.py",
            "Tools/Testing/Sources/test_selection.py",
            "Tools/Testing/Sources/snapshot_shards.py",
            "Tests/Project.swift",
            "Workspace.swift",
            "Tuist/ProjectDescriptionHelpers/TestSuites.swift",
            SOURCE,
        ):
            with self.subTest(path=path):
                self.repo.git("update-ref", "refs/remotes/origin/main", "HEAD")
                self.change(path)
                result = self.validate()
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertIn("matches the deterministic plan", result.stdout)
                self.assertEqual(
                    (self.workdir / "test-arguments").read_text().splitlines(),
                    [
                        "--snapshots",
                        "--shared",
                        "--os",
                        "27.2",
                        "--test-artifacts",
                        str(self.repo.root / "ci-test-build"),
                        "--enumerate-suites",
                        str(self.workdir / "suites.txt"),
                        "--skip-architecture",
                    ],
                )

    def test_enumeration_failure_stops_before_comparing(self):
        self.change("Tests/Project.swift")
        result = self.validate(status=13)
        self.assertEqual(result.returncode, 13, result.stderr)
        self.assertFalse((self.workdir / "suites.txt").exists())

    def test_drift_fails_with_both_missing_and_stale_suite_names(self):
        self.change(SOURCE)
        result = self.validate(suite="ModuleSnapshotTests/UnexpectedTests")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "plan omits ['ModuleSnapshotTests/UnexpectedTests']", result.stderr
        )
        self.assertIn(f"plan contains stale suites ['{SUITE}']", result.stderr)
