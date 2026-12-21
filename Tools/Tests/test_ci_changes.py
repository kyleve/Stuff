import contextlib
import io
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from Tools import ci_changes, ci_paths
from Tools.Tests.ci_test_support import GitRepository


class CIChangesTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="CI changes ü ")
        self.addCleanup(temporary.cleanup)
        self.repo = GitRepository(temporary.name)

    def decision(self, **overrides):
        arguments = {
            "event": "pull_request",
            "base": self.repo.base,
            "head": self.repo.git("rev-parse", "HEAD"),
            "force": False,
        }
        arguments.update(overrides)
        return ci_changes.classify_changes(self.repo.root, **arguments)

    def test_subway_mosaic_with_docs_selects_the_web_job(self):
        self.repo.write("SubwayMosaic/README.md", "Guide")
        self.repo.commit()
        self.assertTrue(self.decision().skip_validation)
        for path in (
            "SubwayMosaic/src/pages/index.astro",
            "SubwayMosaic/public/help.md",
            "SubwayMosaic/tests/browser/signs.spec.ts",
            "SubwayMosaic/astro.config.mjs",
            "SubwayMosaic/playwright.config.ts",
            "SubwayMosaic/tsconfig.json",
            "SubwayMosaic/arrival.jpg",
            "SubwayMosaic/docs/screenshots/arrival.jpg",
            "README.md",
        ):
            self.repo.write(path, "change")
        self.repo.commit()
        result = self.decision()
        self.assertTrue(result.subway_mosaic_only)
        self.assertTrue(result.run_mosaic_browser)
        self.assertFalse(result.skip_validation or result.mr_review_only)
        self.assertFalse(result.run_boundary_tests or result.run_installer_preflight)
        self.assertFalse(self.decision(force=True).subway_mosaic_only)
        self.assertFalse(self.decision(event="workflow_dispatch").subway_mosaic_only)
        self.assertFalse(self.decision(base="").subway_mosaic_only)

    def test_where_core_tests_with_plans_and_specs_use_focused_checks(self):
        self.repo.write("Where/WhereCore/Tests/Helpers/Replica.swift", "// helper")
        self.repo.write("Plans/review/figure.svg", "<svg/>")
        self.repo.write("Shared/CloudSyncKit/ROADMAP.md", "Docs")
        self.repo.commit()
        swift = self.decision()
        self.assertTrue(swift.where_core_only)
        self.assertFalse(swift.skip_validation or swift.tla_only)
        self.assertEqual((), swift.tla_specs)

        for name in ("Visibility", "Compaction"):
            self.repo.write(f"Where/Specifications/{name}/manifest.json", "{}")
            self.repo.write(f"Where/Specifications/{name}/{name}.tla", "module")
            self.repo.write(f"Where/Specifications/{name}/Example.cfg", "config")
        head = self.repo.commit()
        self.repo.git("sparse-checkout", "set", "Tools", ".circleci")
        self.assertFalse((self.repo.root / "Where").exists())
        result = self.decision()
        self.assertEqual(("Compaction", "Visibility"), result.tla_specs)
        self.assertTrue(result.where_core_only)
        self.assertFalse(result.skip_validation or result.tla_only)
        self.assertFalse(result.mr_review_only or result.subway_mosaic_only)
        self.assertFalse(result.run_mosaic_browser or result.run_boundary_tests)
        self.assertFalse(result.run_installer_preflight)
        self.assertFalse(self.decision(force=True).where_core_only)
        command = self.command(head)
        self.assertIn("WhereCore tests and Where specifications", command.stderr)
        self.assertIn(
            "where_core_only=true\ntla_only=false\ntla_specs=Compaction Visibility\n",
            command.stdout,
        )

    def test_model_only_and_mixed_changes_keep_affected_specs(self):
        self.repo.write("Where/Specifications/Run/manifest.json", "{}")
        base = self.repo.commit()
        self.repo.write("Where/Specifications/Run/Check.cfg", "config")
        self.repo.write("Plans/review/README.md", "Docs")
        self.repo.commit()
        result = self.decision(base=base)
        self.assertTrue(result.tla_only)
        self.assertFalse(result.skip_validation or result.where_core_only)
        self.assertEqual(("Run",), result.tla_specs)
        self.repo.write("Where/WhereCore/Sources/Core.swift", "// app code")
        self.repo.commit()
        mixed = self.decision(base=base)
        self.assertFalse(
            mixed.skip_validation or mixed.tla_only or mixed.where_core_only
        )
        self.assertEqual(("Run",), mixed.tla_specs)

    def test_where_tests_cannot_mask_other_inputs_or_unsafe_spec_names(self):
        self.repo.write("Where/WhereCore/Tests/Replica.swift", "// helper")
        self.repo.commit()
        for path in (
            "Where/WhereCore/Sources/Core.swift",
            "Where/WhereCore/Tests/Fixtures/flight.json",
            "Where/WhereCore/TestsExtra/Test.swift",
            "Tests/Project.swift",
            "Tools/test_runner.py",
            "Where/Specifications/Run/test.py",
            "Where/Specifications/Run/nested/Foo.cfg",
            "Where/Specifications/Run\nskip_validation=true/Foo.cfg",
            "Where/Specifications/--list/manifest.json",
            "Where/Specifications/Run Other/Foo.cfg",
        ):
            with self.subTest(path=path):
                self.repo.write(path, "input")
                self.repo.commit()
                decision = self.decision()
                self.assertFalse(decision.tla_only or decision.where_core_only)
                self.assertFalse(decision.skip_validation)
                self.assertEqual((), decision.tla_specs)
                self.repo.git("rm", path)
                self.repo.commit()

    def test_where_tests_require_regular_files_on_both_sides(self):
        path = "Where/WhereCore/Tests/Replica.swift"
        self.repo.write(path, "// test")
        (self.repo.root / path).chmod(0o755)
        executable = self.repo.commit()
        self.assertFalse(self.decision().where_core_only)
        (self.repo.root / path).chmod(0o644)
        self.repo.commit()
        self.assertFalse(self.decision(base=executable).where_core_only)
        self.repo.git("mv", "app.py", "Where/WhereCore/Tests/Moved.swift")
        self.repo.commit()
        self.assertFalse(self.decision().where_core_only)

    def test_deleted_model_and_missing_or_linked_manifest_restore_full_ci(self):
        spec = "Where/Specifications/Run"
        self.repo.write(f"{spec}/manifest.json", "{}")
        self.repo.write(f"{spec}/Run.tla", "module")
        base = self.repo.commit()
        self.repo.git("rm", f"{spec}/manifest.json")
        self.repo.commit()
        missing = self.decision(base=base)
        self.assertFalse(missing.tla_only)
        self.assertEqual(("Run",), missing.tla_specs)
        (self.repo.root / spec / "manifest.json").symlink_to("../../../app.py")
        link = self.repo.commit()
        self.repo.write(f"{spec}/Run.tla", "new module")
        self.repo.commit()
        linked = self.decision(base=link)
        self.assertFalse(linked.tla_only)
        self.assertEqual((), linked.tla_specs)
        self.repo.git("rm", "-r", spec)
        self.repo.write("Where/WhereCore/Tests/Replica.swift", "// helper")
        self.repo.write("Where/Specifications/Other/manifest.json", "{}")
        self.repo.commit()
        removed = self.decision(base=base)
        self.assertFalse(removed.tla_only or removed.where_core_only)
        self.assertEqual(("Other",), removed.tla_specs)

    def test_mixed_mosaic_changes_and_cross_product_moves_keep_full_coverage(self):
        self.repo.write("SubwayMosaic/src/sign.ts", "sign")
        self.repo.commit()
        for path in (
            "SubwayMosaic/package.json",
            "SubwayMosaic/.npmrc",
            "SubwayMosaic/docs/screenshots/generate.py",
            "SubwayMosaic/docs/other.jpg",
            "SubwayMosaicOther/src/app.ts",
            "package-lock.json",
            "eslint.config.mjs",
            "Shared/Flyover/Web/src/app.ts",
            "MrReview/App/Sources/Scene.swift",
            "Tools/ci_changes.py",
        ):
            with self.subTest(path=path):
                self.repo.write(path, "shared")
                self.repo.commit()
                result = self.decision()
                self.assertTrue(result.run_mosaic_browser)
                self.assertFalse(
                    result.subway_mosaic_only
                    or result.mr_review_only
                    or result.skip_validation
                )
                self.repo.git("rm", path)
                self.repo.commit()
        self.repo.git("mv", "app.py", "SubwayMosaic/src/app.py")
        self.repo.commit()
        self.assertFalse(self.decision().subway_mosaic_only)

    def test_mosaic_browser_follows_shared_inputs_and_skips_unrelated_native_edits(
        self,
    ):
        self.repo.write("Shared/Core.swift", "native")
        self.repo.commit()
        self.assertFalse(self.decision().run_mosaic_browser)
        self.assertTrue(self.decision(force=True).run_mosaic_browser)
        self.assertTrue(self.decision(base="").run_mosaic_browser)
        for path in (
            "package-lock.json",
            "Shared/Flyover/Web/package.json",
            "Tools/astro_site.py",
            ".github/workflows/ci.yml",
        ):
            with self.subTest(path=path):
                base = self.repo.git("rev-parse", "HEAD")
                self.repo.write(path, "shared input")
                self.repo.commit()
                self.assertTrue(self.decision(base=base).run_mosaic_browser)

    def test_mosaic_requires_regular_non_executable_files_on_both_sides(self):
        path = "SubwayMosaic/src/app.ts"
        self.repo.write(path, "script")
        (self.repo.root / path).chmod(0o755)
        base = self.repo.commit()
        self.assertFalse(self.decision().subway_mosaic_only)
        (self.repo.root / path).chmod(0o644)
        self.repo.commit()
        self.assertFalse(self.decision(base=base).subway_mosaic_only)
        (self.repo.root / "SubwayMosaic/src/link").symlink_to("../../app.py")
        self.repo.commit()
        self.assertFalse(self.decision().subway_mosaic_only)

    def test_missing_product_runner_keeps_full_validation(self):
        self.repo.git("rm", "MrReview/Tools/test.rb")
        self.repo.commit()
        result = self.decision()
        self.assertFalse(result.mr_review_only or result.skip_validation)
        self.assertTrue(result.run_boundary_tests and result.run_installer_preflight)

    def test_review_and_plan_edits_keep_product_checks(self):
        for path in (
            "MrReview/App/Sources/Scene.swift",
            "MrReview/Tools/Package.resolved",
            "MrReview/MrReviewUI/SnapshotTests/__Snapshots__/example.png",
            "MrReview/App/Resources/copy.md",
            "Plans/review/review/versions/example/files/page.md.source",
            "README.md",
        ):
            self.repo.write(path, "change")
        self.repo.commit()
        result = self.decision()
        self.assertTrue(result.mr_review_only)
        self.assertFalse(result.skip_validation)
        self.assertFalse(result.run_boundary_tests)
        self.assertFalse(result.run_installer_preflight)
        self.assertFalse(self.decision(force=True).mr_review_only)
        self.assertFalse(self.decision(event="workflow_dispatch").mr_review_only)
        self.assertFalse(self.decision(base="").mr_review_only)
        self.assertFalse(
            self.decision(base=self.repo.git("rev-parse", "HEAD")).mr_review_only
        )

    def test_launcher_is_a_product_input_but_review_docs_still_skip(self):
        self.repo.write("MrReview/README.md", "Guide")
        self.repo.commit()
        self.assertTrue(self.decision().skip_validation)
        self.assertFalse(self.decision().mr_review_only)
        self.repo.write("mr-review", "exit 0")
        (self.repo.root / "mr-review").chmod(0o755)
        self.repo.commit()
        self.assertTrue(self.decision().mr_review_only)

    def test_shared_input_or_cross_product_rename_restores_full_coverage(self):
        self.repo.write("MrReview/Tools/service.swift", "service")
        self.repo.commit()
        for path in (
            "Package.swift",
            "Tests/Project.swift",
            "Shared/Core.swift",
            "MrReviewOther/file",
            "mr-review-extra",
            "Tools/ci_paths.py",
            "Where/Resources/Example.md",
            "package-lock.json",
        ):
            with self.subTest(path=path):
                self.repo.write(path, "shared")
                self.repo.commit()
                result = self.decision()
                self.assertFalse(result.mr_review_only or result.skip_validation)
                self.repo.git("rm", path)
                self.repo.commit()
        self.repo.git("mv", "app.py", "MrReview/old.py")
        self.repo.commit()
        self.assertFalse(self.decision().mr_review_only)

    def test_review_symlink_or_executable_plan_cannot_narrow_coverage(self):
        self.repo.write("MrReview/Tools/service.swift", "service")
        (self.repo.root / "MrReview/link").symlink_to("../app.py")
        self.repo.commit()
        self.assertFalse(self.decision().mr_review_only)
        self.repo.git("rm", "MrReview/link")
        self.repo.write("Plans/example/run", "exit 0")
        (self.repo.root / "Plans/example/run").chmod(0o755)
        self.repo.commit()
        self.assertFalse(self.decision().mr_review_only)

    def test_add_edit_delete_and_rename_documentation(self):
        self.repo.git("mv", "README.md", "Renamed.markdown")
        self.repo.write("nested/NEW.MD", "New docs\n")
        self.repo.write("Sources/Feature/AGENTS.md", "Source rules\n")
        self.repo.commit()
        self.assertTrue(self.decision().skip_validation)
        self.repo.write("Renamed.markdown", "Revised docs\n")
        self.repo.git("rm", "nested/NEW.MD")
        self.repo.commit()
        self.assertTrue(self.decision().skip_validation)

    def test_plan_attachments_qualify_alongside_other_documentation(self):
        self.repo.write("README.md", "See the plan.\n")
        self.repo.write("Plans/review/reader.svg", "<svg/>\n")
        self.repo.write("Plans/review/Resources/results.json", "{}\n")
        self.repo.commit()
        self.assertTrue(self.decision().skip_validation)

    def test_plan_exception_is_scoped_to_the_top_level_directory(self):
        for path in (
            "App/Plans/reader.svg",
            "PlansArchive/reader.svg",
            "App/reader.svg",
        ):
            with self.subTest(path=path):
                self.assertFalse(ci_changes.documentation_path(path))

    def test_moving_a_build_input_into_plans_runs_ci(self):
        self.repo.write("App/Resources/reader.svg", "<svg/>\n")
        base = self.repo.commit()
        (self.repo.root / "Plans").mkdir()
        self.repo.git("mv", "App/Resources/reader.svg", "Plans/reader.svg")
        self.repo.commit()
        self.assertFalse(self.decision(base=base).skip_validation)

    def test_mixed_changes_run_ci(self):
        self.repo.write("README.md", "Revised docs\n")
        self.repo.write("app.py", "changed = True\n")
        self.repo.commit()
        self.assertFalse(self.decision().skip_validation)
        self.assertFalse(self.decision().run_boundary_tests)
        self.assertFalse(self.decision().run_installer_preflight)

    def test_installer_inputs_select_preflight(self):
        for path in (
            "Apps/Project.swift",
            "Tests/Project.swift",
            "Workspace.swift",
            "Tuist/ProjectDescriptionHelpers/TestSuites.swift",
            "Tuist/Package.resolved",
            "Tools/repository.rb",
            "Tools/InstallerKit/signing_workflow.rb",
            ".github/installer-apps.json",
            ".github/workflows/installer-distribute-app.yml",
            ".circleci/continue.yml",
            ".mise.toml",
        ):
            with self.subTest(path=path):
                base = self.repo.git("rev-parse", "HEAD")
                self.repo.write(path, "changed\n")
                self.repo.commit()
                self.assertTrue(self.decision(base=base).run_installer_preflight)

    def test_moving_the_old_project_out_of_its_path_selects_preflight(self):
        self.repo.write("Project.swift", "project definition\n")
        base = self.repo.commit()
        self.repo.git("mv", "Project.swift", "old-project.swift")
        self.repo.commit()
        self.assertTrue(self.decision(base=base).run_installer_preflight)

    def test_boundary_inputs_select_the_fixture_suite(self):
        for path in (
            "Where/RegionKit/Tools/convert_boundaries.py",
            "Where/RegionKit/Tools/Tests/test_tracking_accuracy.py",
            "Where/RegionKit/Tools/requirements-boundaries.txt",
            ".github/workflows/ci.yml",
            ".mise.toml",
            "Tools/ci_changes.py",
        ):
            with self.subTest(path=path):
                before = self.repo.git("rev-parse", "HEAD")
                self.repo.write(path, "changed\n")
                self.repo.commit()
                self.assertTrue(self.decision(base=before).run_boundary_tests)

    def test_removing_a_boundary_input_from_its_directory_runs_the_suite(self):
        original = "Where/RegionKit/Tools/tracking_accuracy.py"
        self.repo.write(original, "fixture = True\n")
        base = self.repo.commit()
        self.repo.git("mv", original, "moved.py")
        self.repo.commit()
        self.assertTrue(self.decision(base=base).run_boundary_tests)

    def test_latest_documentation_commit_cannot_hide_earlier_code(self):
        self.repo.write("app.py", "changed = True\n")
        self.repo.commit()
        self.repo.write("README.md", "Revised docs\n")
        self.repo.commit()
        self.assertFalse(self.decision().skip_validation)

    def test_renaming_code_to_markdown_runs_ci(self):
        self.repo.git("mv", "app.py", "app.md")
        self.repo.commit()
        self.assertFalse(self.decision().skip_validation)

    def test_renaming_markdown_to_code_runs_ci(self):
        self.repo.git("mv", "README.md", "README.py")
        self.repo.commit()
        self.assertFalse(self.decision().skip_validation)

    def test_deleted_code_runs_ci(self):
        self.repo.git("rm", "app.py")
        self.repo.commit()
        self.assertFalse(self.decision().skip_validation)

    def test_base_branch_changes_are_not_part_of_the_pr(self):
        self.repo.write("README.md", "Revised docs\n")
        head = self.repo.commit()
        self.repo.git("switch", "main")
        self.repo.write("app.py", "base_only_change = True\n")
        base = self.repo.commit()
        self.assertTrue(self.decision(base=base, head=head).skip_validation)
        self.repo.git("switch", "topic")
        self.repo.git("merge", "main", "--no-edit")
        self.assertTrue(self.decision(base=base).skip_validation)

    def test_diff_is_not_truncated_at_api_path_limits(self):
        for index in range(3100):
            self.repo.write(f"docs/{index}.md", "Docs\n")
        self.repo.commit()
        self.assertTrue(self.decision().skip_validation)
        self.repo.write("z-last.py", "code = True\n")
        self.repo.commit()
        self.assertFalse(self.decision().skip_validation)

    def test_spaces_unicode_and_newlines_in_paths(self):
        self.repo.write("docs/guide ü\nwith spaces.markdown", "Docs\n")
        self.repo.commit()
        self.assertTrue(self.decision().skip_validation)
        self.repo.write("docs/README.md\ncode.py", "code = True\n")
        self.repo.commit()
        self.assertFalse(self.decision().skip_validation)

    def test_empty_diff_runs_ci(self):
        self.assertFalse(self.decision().skip_validation)
        self.assertTrue(self.decision().run_boundary_tests)

    def test_executable_markdown_runs_ci(self):
        (self.repo.root / "README.md").chmod(0o755)
        self.repo.commit()
        self.assertFalse(self.decision().skip_validation)

    def test_deleting_executable_markdown_runs_ci(self):
        (self.repo.root / "README.md").chmod(0o755)
        base = self.repo.commit()
        self.repo.git("rm", "README.md")
        self.repo.commit()
        self.assertFalse(self.decision(base=base).skip_validation)

    def test_symlink_named_markdown_runs_ci(self):
        (self.repo.root / "linked.md").symlink_to("app.py")
        self.repo.commit()
        self.assertFalse(self.decision().skip_validation)

    def test_markdown_inputs_run_ci(self):
        for path in (
            "Where/App/Resources/help.md",
            "Tools/Tests/Fixtures/input.md",
            "Tests/__Snapshots__/reference.md",
            "Site/src/pages/about.md",
            "Site/public/help.markdown",
        ):
            with self.subTest(path=path):
                self.assertFalse(ci_changes.documentation_path(path))
        self.repo.write("Where/App/Resources/help.md", "Rendered copy\n")
        self.repo.commit()
        self.assertFalse(self.decision().skip_validation)

    def test_unverified_push_manual_and_unknown_events_run_ci(self):
        self.repo.write("README.md", "Revised docs\n")
        self.repo.commit()
        for event in ("push", "workflow_dispatch", "api", "", "schedule"):
            with self.subTest(event=event):
                self.assertFalse(self.decision(event=event).skip_validation)
        self.assertFalse(self.decision(force=True).skip_validation)

    def test_missing_or_invalid_history_defaults_to_ci_with_a_reason(self):
        for base in ("", "<nil>", "--help", "f" * 40):
            with self.subTest(base=base):
                decision = self.decision(base=base)
                self.assertFalse(decision.skip_validation)
                self.assertIn("Cannot classify", decision.reason)

    def test_shallow_clone_cannot_silently_skip_ci(self):
        self.repo.write("README.md", "Revised docs\n")
        head = self.repo.commit()
        with tempfile.TemporaryDirectory() as destination:
            clone = Path(destination) / "shallow"
            self.repo.git("clone", "--depth=1", self.repo.root.as_uri(), str(clone))
            decision = ci_changes.classify_changes(
                clone,
                event="pull_request",
                base=self.repo.base,
                head=head,
                force=False,
            )
            self.assertFalse(decision.skip_validation)
            self.assertIn("Cannot classify", decision.reason)

    def test_git_timeout_defaults_to_ci(self):
        with patch.object(
            ci_changes.subprocess,
            "run",
            side_effect=subprocess.TimeoutExpired("git", 60),
        ):
            decision = ci_changes.classify_changes(
                self.repo.root,
                event="pull_request",
                base=self.repo.base,
                head=self.repo.base,
                force=False,
            )
        self.assertFalse(decision.skip_validation)
        self.assertIn("TimeoutExpired", decision.reason)

    def test_raw_records_keep_both_modes_and_non_utf8_names(self):
        records = (
            b":100755 000000 1e4afbd 0000000 D\0old\xff\nname.md\0"
            b":000000 100644 0000000 18f7bcd A\0new\xff\nname.md\0"
        )
        old, new = ci_paths.raw_changes(records)
        self.assertEqual(os.fsencode(old[0]), b"old\xff\nname.md")
        self.assertEqual(old[1], (b"100755", b"000000"))
        self.assertFalse(ci_paths.regular_modes(old[1]))
        self.assertTrue(ci_paths.regular_modes(new[1]))
        self.assertFalse(ci_changes.diff_inputs(records).skip_validation)

    def test_malformed_diff_cannot_approve_a_skip(self):
        for raw in (
            b"record",
            b"record\0",
            b"record\0README.md\0",
            b":100644 100644 1e4afbd 0000000 D\0README.md\0",
            b":000000 100644 0000000 18f7bcd M\0README.md\0",
        ):
            with self.subTest(raw=raw):
                with self.assertRaises(ValueError):
                    ci_changes.diff_inputs(raw)

    def command(self, head):
        result = subprocess.run(
            [
                sys.executable,
                "-m",
                "Tools.ci_changes",
                "--event",
                "pull_request",
                "--base",
                self.repo.base,
                "--head",
                head,
            ],
            cwd=self.repo.root,
            capture_output=True,
            text=True,
            env={**os.environ, "PYTHONDONTWRITEBYTECODE": "1"},
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        return result

    def test_command_emits_github_output_and_diagnostic_separately(self):
        self.repo.write("README.md", "Revised docs\n")
        result = self.command(self.repo.commit())
        self.assertEqual(
            result.stdout,
            "skip_validation=true\nrun_boundary_tests=false\nrun_installer_preflight=false\n"
            "mr_review_only=false\nsubway_mosaic_only=false\nrun_mosaic_browser=false\n"
            "where_core_only=false\ntla_only=false\ntla_specs=\n",
        )
        self.assertIn("complete PR diff", result.stderr)

    def test_command_reports_full_ci_for_missing_history(self):
        stdout, stderr = io.StringIO(), io.StringIO()
        with (
            patch.object(ci_changes, "repository_root", return_value=self.repo.root),
            contextlib.redirect_stdout(stdout),
            contextlib.redirect_stderr(stderr),
        ):
            status = ci_changes.main(
                ["--event", "pull_request", "--base", "", "--head", ""]
            )
        self.assertEqual(status, 0)
        self.assertEqual(
            stdout.getvalue(),
            "skip_validation=false\nrun_boundary_tests=true\nrun_installer_preflight=true\n"
            "mr_review_only=false\nsubway_mosaic_only=false\nrun_mosaic_browser=true\n"
            "where_core_only=false\ntla_only=false\ntla_specs=\n",
        )
        self.assertIn("Running full CI", stderr.getvalue())
