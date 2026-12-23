import contextlib
from functools import cached_property
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from Tools import repository
from Tools.CI.Sources import ci_changes, ci_paths
from Tools.Tests.Support.checkout import copy_inputs
from Tools.CI.Tests.Support.ci_repository import ci_repository
from Tools.Tests.Support.model_fixture import write_model


class CIChangesTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temporary = tempfile.TemporaryDirectory(prefix="CI changes ü ")
        cls.addClassCleanup(temporary.cleanup)
        cls.seed = ci_repository(temporary.name)

    @cached_property
    def repo(self):
        return self.seed.copy_for(self)

    def decision(self, **overrides):
        arguments = {
            "event": "pull_request",
            "base": self.repo.base,
            "head": self.repo.git("rev-parse", "HEAD"),
            "force": False,
        }
        arguments.update(overrides)
        return ci_changes.classify_changes(self.repo.root, **arguments)

    def test_inherited_policy_keeps_models_and_overrides_scoped_shortcuts(self):
        self.repo.write(
            "Tests/Project.swift",
            'unitTests(name: "ToolsSnapshotTests", sources: .paths(["//Tools/**"]))',
        )
        for directory in (
            "Specifications",
            "Web/SubwayMosaic",
            "Apple/Apps/MrReview",
            "Tools",
        ):
            self.repo.write(
                f"{directory}/.ciconfig",
                '{"version":1,"alsoTests":["ToolsSnapshotTests"]}',
            )
        base = self.repo.commit()
        self.assertEqual(self.decision().reason_code, "global_input")
        write_model(self.repo.root, "Model")
        for path in (
            "Specifications/Where/Model/Current.cfg",
            "Web/SubwayMosaic/src/file.ts",
            "Apple/Apps/MrReview/App/Scene.swift",
            "Tools/Tests/test_new.py",
        ):
            if not path.startswith("Specifications/"):
                self.repo.write(path, "content")
            head = self.repo.commit()
            with self.subTest(path=path):
                result = self.decision(base=base)
                self.assertEqual(result.selection, "full")
                self.assertEqual(result.reason_code, "declared_consumer")
                self.assertFalse(result.violation)
                self.assertIn("ToolsSnapshotTests", result.reason)
                if path.startswith("Specifications/"):
                    self.assertEqual(("Model",), result.tla_specs)
            base = head
        self.repo.git("mv", "Apple/Apps/MrReview/App/Scene.swift", "README.markdown")
        head = self.repo.commit()
        self.assertEqual(self.decision(base=base).reason_code, "declared_consumer")
        self.repo.git("sparse-checkout", "set", "Tools", ".circleci")
        self.assertEqual(self.decision(base=base).reason_code, "declared_consumer")
        self.assertIn("selection=full", self.command(head, base=base).stdout)

    def test_invalid_policy_survives_full_run_and_successful_model_output(self):
        write_model(self.repo.root, "Baseline")
        self.repo.write(
            "Tests/Project.swift",
            'unitTests(name: "ToolsSnapshotTests", sources: .paths(["//Tools/**"]))',
        )
        self.repo.write("Docs/.ciconfig", '{"version":1,"alsoTests":["MissingTests"]}')
        head = self.repo.commit()
        for options in ({}, {"force": True}, {"base": "1" * 40}):
            with self.subTest(options=options):
                result = self.decision(**options)
                self.assertTrue(result.violation)
                self.assertEqual(result.selection, "full")
                self.assertEqual(result.reason_code, "invalid_policy")
                self.assertEqual(result.examples, ("Docs/.ciconfig",))
                self.assertFalse(ci_changes.consistent_outputs(result.outputs()))
        command = self.command(head)
        self.assertIn("tla_specs=Baseline", command.stdout)
        self.assertIn("violation=true", command.stdout)
        self.assertIn("MissingTests", command.stderr)
        self.assertIn("Docs/.ciconfig", command.stderr)

    def test_inventory_code_forces_full_but_a_plan_needs_no_source_scan(self):
        self.repo.write("Tools/.ciconfig", '{"version":2,"alsoSuites":["region:gis"]}')
        base = self.repo.commit()
        self.repo.write("Plans/README.md", "plan only")
        self.repo.commit()
        with patch.object(
            repository, "git_blobs", wraps=repository.git_blobs
        ) as batches:
            self.assertEqual(self.decision(base=base).selection, "documentation")
        self.assertEqual(
            [oid for call in batches.call_args_list for oid in call.args[1]],
            [self.repo.git("rev-parse", "HEAD:Tools/.ciconfig").encode()],
        )
        self.repo.write("Tools/CI/Sources/ci_inventory.py", "# changed policy")
        self.repo.commit()
        self.assertEqual(self.decision(base=base).reason_code, "global_input")

    def test_worktree_policy_divergence_cannot_take_the_documentation_shortcut(self):
        self.repo.write("README.md", "guide")
        head = self.repo.commit()
        self.repo.write("Tools/CI/Sources/ci_paths.py", "# divergent")
        self.assertEqual(self.decision(checkout=head).reason_code, "checkout_mismatch")
        self.repo.write(".ciconfig", "bad")
        self.assertTrue(self.decision(checkout=head).violation)
        self.assertEqual(self.decision().selection, "documentation")

    def test_removing_invalid_policy_can_recover_after_full_validation(self):
        self.repo.write("Docs/.ciconfig", "bad")
        invalid = self.repo.commit()
        self.repo.write("Docs/README.md", "still invalid")
        self.repo.commit()
        self.assertTrue(self.decision(base=invalid).violation)
        self.repo.git("rm", "Docs/.ciconfig")
        self.repo.commit()
        result = self.decision(base=invalid)
        self.assertEqual(result.selection, "full")
        self.assertFalse(result.violation)

    def test_unreadable_policy_widens_without_inventing_a_violation(self):
        self.repo.write("README.md", "guide")
        self.repo.commit()
        with patch.object(
            ci_changes, "load_declarations", side_effect=OSError("secret")
        ):
            result = self.decision()
        self.assertEqual(result.selection, "full")
        self.assertEqual(result.reason_code, "unavailable_evidence")
        self.assertFalse(result.violation)
        self.assertNotIn("secret", result.reason)

    def test_combined_selection_cannot_drop_an_independent_worker(self):
        self.repo.write(".bumper/Tests/Rule.swift", "edit")
        self.repo.write("Apple/Apps/Where/WhereCore/Sources/Core.swift", "edit")
        self.repo.commit()
        selected = self.decision()
        self.assertEqual(selected.selection, "native")
        self.assertFalse(selected.violation)
        with patch.object(
            ci_changes, "diff_inputs", return_value=ci_changes.Decision("tools", "")
        ):
            missing = self.decision()
        self.assertTrue(missing.violation)
        self.assertEqual(missing.selection, "full")
        self.assertEqual(missing.reason_code, "unsafe_omission")
        self.assertIn("run_architecture", missing.reason)
        self.assertEqual(missing.examples, (".bumper/Tests/Rule.swift",))

    def test_markdown_with_a_site_consumer_does_not_bypass_its_checks(self):
        for path, expected in (
            ("Web/InstallerKit/Guide.md", "native"),
            ("Web/SubwayMosaic/tests/Guide.md", "sites"),
            ("Web/Flyover/tests/Guide.md", "tools"),
            ("Web/Flyover/README.md", "documentation"),
        ):
            with self.subTest(path=path):
                self.assertEqual(ci_changes.path_inputs([path]).selection, expected)

    def test_reports_and_discovered_tests_keep_lint_and_tool_tests(self):
        for path in (
            "Tools/Reports/Sources/new_report.py",
            "Tools/Tests/test_new_report.py",
            "Tools/Tests/new_command_test.rb",
            "Tools/README.md",
        ):
            self.repo.write(path, "input")
        self.repo.commit()
        result = self.decision()
        self.assertEqual(result.selection, "tools")
        self.assertTrue(result.can_reuse)
        self.assertFalse(result.skip_validation or result.run_native)
        self.assertEqual(
            {key for key, value in result.outputs().items() if value == "true"},
            {"run_lint", "run_tools"},
        )
        self.assertEqual(self.decision(force=True).selection, "full")

    def test_moving_a_private_case_keeps_its_existing_tool_route(self):
        old = "Tools/Example/Tests/test_render.py"
        moved = "Tools/Example/Renderer/Tests/test_render.py"
        self.repo.write(old, "import unittest")
        before = self.repo.commit()
        (self.repo.root / moved).parent.mkdir(parents=True)
        self.repo.git("mv", old, moved)
        self.repo.commit()
        decision = self.decision(base=before)
        self.assertEqual(decision.selection, "tools")
        self.assertTrue(decision.run_tools)
        self.assertFalse(decision.run_native or decision.run_installer_preflight)
        for other in (
            "Tools/Example/Renderer/Tests/Support/test_same.py",
            "Tools/Example/Renderer/Tests/Fixtures/test_input.py",
            "Tools/Example/Renderer/Tests/unknown.json",
        ):
            self.assertTrue(ci_changes.path_inputs([other]).run_native)

    def test_moving_installer_content_to_an_independent_site_keeps_both_sides(self):
        old = "Web/InstallerKit/src/theme.css"
        self.repo.write(old, "body {}")
        base = self.repo.commit()
        new = "Web/SubwayMosaic/src/theme.css"
        (self.repo.root / new).parent.mkdir(parents=True, exist_ok=True)
        self.repo.git("mv", old, new)
        self.repo.commit()
        decision = self.decision(base=base)
        self.assertTrue(decision.run_native)

    def test_tooling_scope_excludes_undiscovered_tests_fixtures_and_shared_inputs(self):
        for path in (
            "Apple/Shared/CreditKit/Tools/Tests/generate_attribution_test.rb",
            "Apple/Apps/Where/RegionKit/Tools/Boundaries/Tests/test_convert_boundaries.py",
            "Apple/Apps/Where/Tools/Tests/Commands/Fixtures/test_page.py",
            "Apple/Apps/Where/Sources/Tools/Tests/Commands/test_page.py",
            "Apple/Apps/Where/Tools/Tests/Commands/nested/test_page.py",
            "Tools/Tests/Fixtures/test_page.py",
            "Tools/Tests/other/test_page.py",
            "Tools/Fixtures/Tests/test_page.py",
            "Tools/vendor/Tests/test_page.py",
            "Tools/SnapshotTests/Tests/test_page.py",
            "Tools/Tests/test_bad-name.py",
            "Tools/Tests/test_page.py\n",
            "Tools/Tests/helper.py",
            "Tools/Reports/unknown.sh",
            "Tools/ReportsExtra/analysis.py",
            "Tools/Web/Tests/lint_rules.test.mjs",
            "Tools/CI/Sources/ci_changes.py",
            "Tools/InstallerKit/Website/Sources/installer_update_site.py",
            ".circleci/Tests/Helpers/test_input.py",
            ".circleci/selection.py",
            ".agents/skills/example/other/openai.yaml",
            ".agents/skills/example/agents/other.yaml",
            ".bumper/Tests/Fixtures/Example.swift",
            "Web/Flyover/package.json",
            "Web/Flyover/.npmrc",
            "Web/FlyoverExtra/src/App.ts",
            "Web/InstallerKit/src/theme.css",
            "Web/FutureSite/src/theme.css",
        ):
            with self.subTest(path=path):
                self.assertIsNone(ci_paths.independent_input(path))

    def test_independent_paths_require_unambiguous_ownership_and_regular_modes(self):
        for path, selection in (
            ("Tools/Reports/Tests/test_week.py", "tools"),
            ("Tools/New/Tests/command_test.rb", "tools"),
            ("Apple/Shared/CreditKit/Tools/Tests/Commands/graph_test.rb", "tools"),
            ("Apple/Apps/Example/Tools/Tests/Commands/test_archive.py", "tools"),
            ("Apple/Apps/Example/Kit/Tools/Tests/Commands/region_test.rb", "tools"),
            ("Web/Flyover/src/pages/index.astro", "tools"),
            ("Web/Flyover/playwright.config.ts", "tools"),
            ("Web/Flyover/tests/browser/quality.spec.ts", "tools"),
            (".bumper/Sources/Rules.swift", "architecture"),
            (".circleci/Tests/test_worker.py", "tools"),
            (".agents/skills/demo/agents/openai.yaml", "tools"),
        ):
            with self.subTest(path=path):
                for record, expected in (
                    (b":000000 100644 0000000 18f7bcd A", selection),
                    (b":100644 100755 18f7bcd 18f7bcd M", "native"),
                    (b":100755 000000 18f7bcd 0000000 D", "native"),
                ):
                    raw = record + b"\0" + os.fsencode(path) + b"\0"
                    self.assertEqual(ci_changes.diff_inputs(raw).selection, expected)

    def test_tooling_rename_and_unsafe_modes_keep_native_coverage(self):
        self.repo.write("Tools/Reports/Sources/summary.py", "report")
        self.repo.git("mv", "app.py", "Tools/Reports/Sources/moved.py")
        base = self.repo.commit()
        self.assertEqual(self.decision().selection, "native")
        (self.repo.root / "Tools/Reports/Sources/summary.py").chmod(0o755)
        executable = self.repo.commit()
        self.assertEqual(self.decision(base=base).selection, "native")
        self.repo.git("rm", "Tools/Reports/Sources/summary.py")
        deleted = self.repo.commit()
        self.assertEqual(self.decision(base=executable).selection, "native")
        (self.repo.root / "Tools/Tests").mkdir(exist_ok=True)
        (self.repo.root / "Tools/Tests/test_link.py").symlink_to("../ci_paths.py")
        self.repo.commit()
        self.assertEqual(self.decision(base=deleted).selection, "native")

    def test_site_only_route_retains_non_site_readers(self):
        site = "Web/SubwayMosaic/src/sign.ts"
        self.repo.write(site, "original")
        for reader in (
            "Tools/Reports/Tests/test_weekly.py",
            ".circleci/Tests/test_data.py",
        ):
            self.repo.write(reader, f'open("{site}").read()')
        base = self.repo.commit()
        self.repo.write(site, "revised")
        self.repo.commit()
        decision = self.decision(base=base)
        self.assertEqual(decision.selection, "tools")
        self.assertTrue(decision.run_tools)
        self.assertEqual(decision.tool_groups, "all")
        self.assertFalse(decision.run_native)

    def test_subway_mosaic_with_docs_selects_the_web_job(self):
        self.repo.write("Web/SubwayMosaic/README.md", "Guide")
        self.repo.commit()
        self.assertTrue(self.decision().skip_validation)
        for path in (
            "Web/SubwayMosaic/src/pages/index.astro",
            "Web/SubwayMosaic/public/help.md",
            "Web/SubwayMosaic/tests/browser/signs.spec.ts",
            "Web/SubwayMosaic/astro.config.mjs",
            "Web/SubwayMosaic/playwright.config.ts",
            "Web/SubwayMosaic/tsconfig.json",
            "Web/SubwayMosaic/arrival.jpg",
            "Web/SubwayMosaic/docs/screenshots/arrival.jpg",
            "README.md",
        ):
            self.repo.write(path, "change")
        self.repo.commit()
        result = self.decision()
        self.assertEqual(result.selection, "sites")
        self.assertFalse(result.skip_validation or result.run_native)
        self.assertFalse(result.run_boundary_tests or result.run_installer_preflight)
        self.assertNotEqual(self.decision(force=True).selection, "sites")
        self.assertNotEqual(self.decision(event="workflow_dispatch").selection, "sites")
        self.assertNotEqual(self.decision(base="").selection, "sites")

    def test_test_edits_and_specs_have_independent_owners(self):
        self.repo.write(
            "Apple/Apps/Where/WhereCore/Tests/Helpers/Replica.swift", "// helper"
        )
        self.repo.write("Plans/review/figure.svg", "<svg/>")
        self.repo.write("Shared/CloudSyncKit/ROADMAP.md", "Docs")
        self.repo.commit()
        swift = self.decision()
        self.assertEqual(swift.selection, "native")
        self.assertEqual((), swift.tla_specs)
        for name in ("Visibility", "Compaction"):
            write_model(self.repo.root, name)
        head = self.repo.commit()
        command = self.command(head)
        self.assertIn("tla_specs=Compaction Visibility\n", command.stdout)
        self.repo.git("sparse-checkout", "set", "Tools", ".circleci")
        self.assertFalse((self.repo.root / "Where").exists())
        result = self.decision()
        self.assertEqual(("Compaction", "Visibility"), result.tla_specs)
        self.assertEqual(swift.selection, result.selection)
        self.assertTrue(result.run_native)
        self.assertFalse(result.run_boundary_tests)
        self.assertFalse(result.run_installer_preflight)

    def test_model_work_can_accompany_every_product(self):
        write_model(self.repo.root, "Run")
        self.repo.commit()
        result = self.decision()
        self.assertFalse(result.run_native or result.skip_validation)
        self.assertEqual(("Run",), result.tla_specs)
        for path, expected in (
            ("Apple/Apps/MrReview/App/Scene.swift", "review"),
            ("Web/SubwayMosaic/src/app.ts", "sites"),
            ("Apple/Apps/Where/WhereCore/Sources/Core.swift", "native"),
        ):
            with self.subTest(path=path):
                self.repo.write(path, "input")
                self.repo.commit()
                result = self.decision()
                self.assertEqual(result.selection, expected)
                self.assertEqual(result.tla_specs, ("Run",))
                self.repo.git("rm", path)
                self.repo.commit()

    def test_unsafe_names_or_files_fail_without_exposing_github_outputs(self):
        for path in (
            "Specifications/Where/Run/test.py",
            "Specifications/Where/Run/nested/Foo.cfg",
            "Specifications/Where/Run\nrun_lint=false/Foo.cfg",
            "Specifications/Where/--list/manifest.json",
            "Specifications/Where/Run Other/Foo.cfg",
        ):
            with self.subTest(path=path):
                self.repo.write(path, "input")
                head = self.repo.commit()
                self.assertTrue(self.decision().model_error)
                result = self.command(head, status=1)
                self.assertEqual(result.stdout, "")
                self.repo.git("rm", path)
                self.repo.commit()

    def test_declarations_inside_models_preserve_the_model_and_the_native_consumer(
        self,
    ):
        self.repo.write(
            "Tests/Project.swift",
            'unitTests(name: "ToolsSnapshotTests", sources: .paths(["//Tools/**"]))',
        )
        write_model(self.repo.root, "Model")
        base = self.repo.commit()
        directory = "Specifications/Where/Model"
        config = f"{directory}/.ciconfig"
        self.repo.write(config, '{"version":1,"alsoTests":["ToolsSnapshotTests"]}')
        head = self.repo.commit()
        result = self.decision(base=base)
        self.assertEqual(result.selection, "full")
        self.assertFalse(result.model_error or result.violation)
        self.repo.write(f"{directory}/Current.cfg", "CONSTANT changed")
        self.repo.commit()
        result = self.decision(base=head)
        self.assertEqual(result.tla_specs, ("Model",))
        self.assertEqual(result.reason_code, "declared_consumer")
        (self.repo.root / config).chmod(0o755)
        self.repo.commit()
        with self.assertRaises(ValueError):
            ci_changes.validate_models(self.repo.root, ["Model"])

    def test_layout_move_preserves_the_reason_for_full_validation(self):
        write_model(self.repo.root, "Run")
        old = self.repo.root / "Where/Specifications"
        old.parent.mkdir(exist_ok=True)
        current = self.repo.root / "Specifications/Where"
        current.rename(old)
        base = self.repo.commit()
        old.rename(current)
        self.repo.write("Package.swift", "// product move")
        self.repo.commit()
        result = self.decision(base=base)
        self.assertEqual(result.selection, "full")
        self.assertEqual(result.reason_code, "global_input")
        self.assertEqual(result.examples, ("Package.swift",))
        self.assertEqual(result.tla_specs, ("Run",))

    def test_deleted_model_widens_coverage_but_keeps_surviving_models(self):
        directory = write_model(self.repo.root, "Run")
        base = self.repo.commit()
        self.repo.git("rm", str(directory / "manifest.json"))
        self.repo.commit()
        self.assertTrue(self.decision(base=base).model_error)
        (directory / "manifest.json").symlink_to("../../../app.py")
        link = self.repo.commit()
        self.repo.write("Specifications/Where/Run/Run.tla", "new module")
        self.repo.commit()
        self.assertTrue(self.decision(base=link).model_error)
        self.repo.git("rm", "-r", str(directory))
        write_model(self.repo.root, "Other")
        self.repo.commit()
        removed = self.decision(base=base)
        self.assertEqual(removed.selection, "full")
        self.assertIn("Removed model", removed.reason)
        self.assertEqual(("Other",), removed.tla_specs)

    def test_checker_edits_and_unavailable_ranges_discover_the_whole_checkout(self):
        write_model(self.repo.root, "Visibility")
        write_model(self.repo.root, "Compaction")
        base = self.repo.commit()
        self.repo.write("tla-check", "checker")
        head = self.repo.commit()
        for before in (base, head, "", "1" * 40):
            with self.subTest(base=before):
                result = self.command(head, base=before)
                self.assertIn("tla_specs=Compaction Visibility\n", result.stdout)
                if before != base:
                    self.assertIn("selection=full", result.stdout)
        self.assertIn(
            "tla_specs=Compaction Visibility", self.command(head, force=True).stdout
        )

    def test_checker_with_deleted_model_still_discovers_merge_only_additions(self):
        self.repo.git("switch", "main")
        write_model(self.repo.root, "Keep")
        write_model(self.repo.root, "Remove")
        self.repo.commit()
        self.repo.git("switch", "-c", "checker")
        self.repo.git("rm", "-r", "Specifications/Where/Remove")
        self.repo.write("tla-check", "checker")
        head = self.repo.commit()
        self.repo.git("switch", "main")
        write_model(self.repo.root, "New")
        base = self.repo.commit()
        self.repo.git("merge", "checker", "--no-edit")
        result = self.command(
            head, base=base, checkout=self.repo.git("rev-parse", "HEAD")
        )
        self.assertIn("selection=full", result.stdout)
        self.assertIn("tla_specs=Keep New", result.stdout)

    def test_branch_deletion_cannot_hide_an_incomplete_concern_in_the_merge(self):
        self.repo.git("switch", "main")
        write_model(self.repo.root, "Keep")
        write_model(self.repo.root, "Removed")
        self.repo.commit()
        self.repo.git("switch", "-c", "remove")
        self.repo.git("rm", "-r", "Specifications/Where/Removed")
        head = self.repo.commit()
        self.repo.git("switch", "main")
        self.repo.write("Specifications/Where/Removed/New.cfg", "new case")
        base = self.repo.commit()
        self.repo.git("merge", "remove", "--no-edit")
        checkout = self.repo.git("rev-parse", "HEAD")
        self.assertEqual(self.decision(head=head, base=base).selection, "full")
        unsafe = self.command(head, base=base, checkout=checkout, status=1)
        self.assertEqual(unsafe.stdout, "")
        self.assertIn(
            "Missing Specifications/Where/Removed/manifest.json", unsafe.stderr
        )

    def test_merge_rechecks_unchanged_siblings_and_blocks_unsafe_inputs(self):
        directory = write_model(self.repo.root, "Run")
        self.repo.git("switch", "main")
        self.repo.commit()
        self.repo.git("switch", "-c", "model")
        (directory / "Run.tla").write_text("PR content")
        head = self.repo.commit()
        self.repo.git("switch", "main")
        (directory / "Old.cfg").write_text("base")
        base = self.repo.commit()
        self.repo.git("merge", "model", "--no-edit")
        checkout = self.repo.git("rev-parse", "HEAD")
        result = self.command(head, base=base, checkout=checkout)
        self.assertIn("selection=full", result.stdout)
        self.assertIn("tla_specs=Run", result.stdout)
        self.repo.git("switch", "-c", "unsafe", base)
        (directory / "Link.cfg").symlink_to("Current.cfg")
        base = self.repo.commit()
        self.repo.git("merge", "model", "--no-edit")
        checkout = self.repo.git("rev-parse", "HEAD")
        self.assertFalse(self.decision(head=head, base=base).model_error)
        unsafe = self.command(head, base=base, checkout=checkout, status=1)
        self.assertIn("Link.cfg", unsafe.stderr)
        self.assertEqual(unsafe.stdout, "")
        self.assertIn("checked-out commit", self.command(head, status=1).stderr)

    def assert_mixed_route(self, product, path, expected):
        self.assertEqual(ci_changes.ownership_input(path), expected == "full")
        if expected != "full":
            self.assertEqual(
                ci_changes.path_inputs([product, path]).selection, expected
            )

    def test_mixed_mosaic_changes_and_cross_product_moves_keep_full_coverage(self):
        editor = "Web/SubwayMosaic/src/sign.ts"
        for path, expected in (
            ("Web/SubwayMosaic/package.json", "full"),
            ("Web/SubwayMosaic/.npmrc", "native"),
            ("Web/SubwayMosaic/docs/screenshots/generate.py", "native"),
            ("Web/SubwayMosaic/docs/other.jpg", "native"),
            ("Web/SubwayMosaicOther/src/app.ts", "native"),
            ("package-lock.json", "full"),
            ("eslint.config.mjs", "native"),
            ("Web/Flyover/src/app.ts", "tools"),
            ("Apple/Apps/MrReview/App/Sources/Scene.swift", "native"),
            ("Tools/CI/Sources/ci_changes.py", "full"),
        ):
            with self.subTest(path=path):
                self.assert_mixed_route(editor, path, expected)
        self.repo.write(editor, "sign")
        self.repo.git("mv", "app.py", "Web/SubwayMosaic/src/app.py")
        self.repo.commit()
        self.assertNotEqual(self.decision().selection, "sites")

    def test_mosaic_requires_regular_non_executable_files_on_both_sides(self):
        path = "Web/SubwayMosaic/src/app.ts"
        self.repo.write(path, "script")
        (self.repo.root / path).chmod(0o755)
        base = self.repo.commit()
        self.assertNotEqual(self.decision().selection, "sites")
        (self.repo.root / path).chmod(0o644)
        self.repo.commit()
        self.assertNotEqual(self.decision(base=base).selection, "sites")
        (self.repo.root / "Web/SubwayMosaic/src/link").symlink_to("../../../app.py")
        self.repo.commit()
        self.assertNotEqual(self.decision().selection, "sites")

    def test_missing_product_runner_keeps_full_validation(self):
        self.repo.git("rm", "Apple/Apps/MrReview/Tools/test.rb")
        self.repo.commit()
        result = self.decision()
        self.assertEqual(result.selection, "full")
        self.assertTrue(result.run_boundary_tests and result.run_installer_preflight)

    def test_old_runner_cannot_enable_focus_for_the_apple_app(self):
        self.repo.git("rm", "Apple/Apps/MrReview/Tools/test.rb")
        self.repo.write("MrReview/Tools/test.rb", "old runner")
        base = self.repo.commit()
        self.repo.write("Apple/Apps/MrReview/App/Resources/copy.md", "release notes")
        self.repo.commit()
        self.assertEqual(self.decision(base=base).selection, "full")

    def test_review_and_plan_edits_keep_product_checks(self):
        for path in (
            "Apple/Apps/MrReview/App/Sources/Scene.swift",
            "Apple/Apps/MrReview/Tools/Package.resolved",
            "Apple/Apps/MrReview/MrReviewUI/SnapshotTests/__Snapshots__/example.png",
            "Apple/Apps/MrReview/App/Resources/copy.md",
            "Plans/review/review/versions/example/files/page.md.source",
            "README.md",
        ):
            self.repo.write(path, "change")
        self.repo.commit()
        result = self.decision()
        self.assertEqual(result.selection, "review")
        self.assertFalse(result.skip_validation)
        self.assertFalse(result.run_boundary_tests)
        self.assertFalse(result.run_installer_preflight)
        for overrides in (
            {"force": True},
            {"event": "workflow_dispatch"},
            {"base": ""},
            {"base": self.repo.git("rev-parse", "HEAD")},
        ):
            with self.subTest(overrides=overrides):
                self.assertEqual(self.decision(**overrides).selection, "full")

    def test_launcher_is_a_product_input_but_review_docs_still_skip(self):
        self.repo.write("Apple/Apps/MrReview/README.md", "Guide")
        self.repo.commit()
        self.assertTrue(self.decision().skip_validation)
        self.assertNotEqual(self.decision().selection, "review")
        self.repo.write("mr-review", "exit 0")
        (self.repo.root / "mr-review").chmod(0o755)
        self.repo.commit()
        self.assertEqual(self.decision().selection, "review")

    def test_shared_input_or_cross_product_rename_restores_full_coverage(self):
        reader = "Apple/Apps/MrReview/Tools/service.swift"
        for path, expected in (
            ("Package.swift", "full"),
            ("Tests/Project.swift", "full"),
            ("Shared/Core.swift", "native"),
            ("Apple/Apps/MrReviewOther/file", "native"),
            ("MrReview/App/Sources/Scene.swift", "native"),
            ("mr-review-extra", "native"),
            (".circleci/mr_review_tests.py", "full"),
            ("Tools/Testing/Sources/mr_review_tests.py", "full"),
            ("Tools/CI/Sources/ci_paths.py", "full"),
            ("Where/Resources/Example.md", "native"),
            ("package-lock.json", "full"),
        ):
            with self.subTest(path=path):
                self.assert_mixed_route(reader, path, expected)
        self.repo.write(reader, "service")
        self.repo.git("mv", "app.py", "Apple/Apps/MrReview/old.py")
        self.repo.commit()
        self.assertNotEqual(self.decision().selection, "review")

    def test_review_symlink_or_executable_plan_cannot_narrow_coverage(self):
        self.repo.write("Apple/Apps/MrReview/Tools/service.swift", "service")
        (self.repo.root / "Apple/Apps/MrReview/link").symlink_to("../../../app.py")
        self.repo.commit()
        self.assertNotEqual(self.decision().selection, "review")
        self.repo.git("rm", "Apple/Apps/MrReview/link")
        self.repo.write("Plans/example/run", "exit 0")
        (self.repo.root / "Plans/example/run").chmod(0o755)
        self.repo.commit()
        self.assertNotEqual(self.decision().selection, "review")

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
            "Tools/InstallerKit/Sources/signing_workflow.rb",
            "Tools/InstallerKit/Signing/Sources/signing_preflight.rb",
            "Tools/InstallerKit/Signing/Sources/signing_profiles.py",
            "Tools/InstallerKit/Distribution/Sources/signing_command.rb",
            "Tools/InstallerKit/Registry/Sources/installer_apps.py",
            "Tools/InstallerKit/signing_workflow.rb",
            ".github/installer-apps.json",
            ".github/workflows/installer-distribute-app.yml",
            ".circleci/continue.yml",
            ".mise.toml",
        ):
            with self.subTest(path=path):
                self.assertTrue(ci_changes.path_inputs([path]).run_installer_preflight)

    def test_tools_shortcut_cannot_disable_the_unsigned_host_job(self):
        path = "Tools/InstallerKit/Sources/signing_preflight.rb"
        for paths in ([path], [path, "Tools/Reports/Tests/test_report.py"]):
            decision = ci_changes.path_inputs(paths, scopes={path: "tool groups"})
            self.assertTrue(decision.run_native and decision.run_installer_preflight)
            self.assertTrue(ci_changes.consistent_outputs(decision.outputs()))

    def test_signing_move_and_followup_both_require_a_runnable_preflight(self):
        old = "Tools/InstallerKit/Sources/signing_preflight.rb"
        moved = "Tools/InstallerKit/Signing/Sources/signing_preflight.rb"
        self.repo.write(old, "# validate")
        base = self.repo.commit()
        (self.repo.root / moved).parent.mkdir(parents=True, exist_ok=True)
        self.repo.git("mv", old, moved)
        for edit in (None, moved, "Tools/Reports/Tests/test_report.py"):
            if edit:
                self.repo.write(edit, "# followup")
            self.repo.commit()
            result = self.decision(base=base)
            self.assertTrue(result.run_native and result.run_installer_preflight)
            self.assertTrue(ci_changes.consistent_outputs(result.outputs()))
            if not edit:
                base = self.repo.git("rev-parse", "HEAD")

    def test_moving_the_old_project_out_of_its_path_selects_preflight(self):
        self.repo.write("Project.swift", "project definition\n")
        base = self.repo.commit()
        self.repo.git("mv", "Project.swift", "old-project.swift")
        self.repo.commit()
        self.assertTrue(self.decision(base=base).run_installer_preflight)

    def assert_policy_input(self, path):
        with self.subTest(path=path):
            base = self.repo.git("rev-parse", "HEAD")
            self.repo.write(path, "# changed policy")
            self.repo.commit()
            decision = self.decision(base=base)
            self.assertEqual(decision.selection, "full")
            self.assertEqual(decision.reason_code, "global_input")
            self.assertTrue(decision.run_native and decision.run_tools)

    def test_workspace_import_parser_changes_need_full_coverage(self):
        for suffix in ("mjs", "py", "inputs.txt"):
            self.assert_policy_input(
                f"Tools/Web/Imports/Sources/workspace_imports.{suffix}"
            )

    def test_moved_policy_inputs_keep_full_validation_in_both_layouts(self):
        for root, module, file in (
            ("InstallerKit", "Registry", "installer_apps.py"),
            ("InstallerKit", "Registry", "installer_inputs.py"),
            ("Testing", "NativeGraph", "native_graph.py"),
            ("Testing", "Selection", "test_selection.py"),
            ("Testing", "ToolRunner", "tool_tests.py"),
            ("Testing", "ToolRunner", "tool_tests.rb"),
            ("Pages", "SiteRegistry", "sites.py"),
        ):
            for directory in ("", module + "/"):
                self.assert_policy_input(f"Tools/{root}/{directory}Sources/{file}")

    def test_the_shared_file_transaction_also_runs_offline_region_generation(self):
        copy_inputs(__file__, self.repo.root)
        path = "Tools/Shared/FileTransaction/Sources/file_transaction.rb"
        self.repo.write(path, "# original")
        base = self.repo.commit()
        self.repo.write(path, "# changed")
        self.repo.commit()
        decision = self.decision(base=base)
        self.assertTrue(decision.run_region_check)
        self.assertFalse(decision.run_boundary_tests)

    def test_region_work_is_additive_and_verified_against_the_pinned_diff(self):
        tools = ci_paths.REGION_TOOLS
        converter = tools + "Boundaries/Tests/test_europe.py"
        report = tools + "Boundaries/Inputs/release/report.json"
        self.repo.write(tools + "Tests/Commands/region_test.rb", "")
        self.repo.write("Tools/Other/Tests/test_other.py", "")
        self.repo.write(
            tools + "Boundaries/Inputs/.ciconfig",
            '{"version":2,"alsoSuites":["region:offline"]}',
        )
        self.repo.write(report, "{}")
        self.repo.write(converter, "# original")
        base = self.repo.commit()
        self.repo.write(converter, "# edit")
        split = self.repo.commit()
        gis = self.decision(base=base)
        self.assertTrue(gis.run_boundary_tests)
        self.assertFalse(gis.run_native or gis.run_region_check)
        self.assertEqual(gis.tool_groups, ":empty")
        self.repo.write(report, '{"changed":true}')
        head = self.repo.commit()
        release = self.decision(base=split)
        self.assertTrue(release.run_region_check)
        self.assertFalse(release.run_native or release.run_boundary_tests)
        self.assertEqual(release.tool_groups, "RegionKit")
        both = self.decision(base=base)
        self.assertTrue(both.run_region_check and both.run_boundary_tests)
        self.assertEqual(both.tool_groups, "RegionKit")
        env = dict(
            GITHUB_EVENT_NAME="pull_request",
            CI_BASE_SHA=base,
            CI_HEAD_SHA=head,
            GITHUB_SHA=head,
        )
        self.assertTrue(
            ci_changes._verified_assignment(self.repo.root, both.outputs(), env)
        )
        self.assertFalse(
            ci_changes._verified_assignment(self.repo.root, release.outputs(), env)
        )

    def test_generator_declaration_retains_models_on_a_route_without_tools(self):
        models = ci_changes.path_inputs(["Specifications/Where/Sync/Sync.tla"])
        combined = ci_changes.with_regions(models, {"region:offline"})
        self.assertEqual(combined.selection, "full")
        self.assertEqual(combined.tla_specs, ("Sync",))
        self.assertTrue(combined.run_region_check)

    def test_shared_geometry_and_europe_inputs_require_both_generators(self):
        for relative in (
            "Sources/tiny_wkb.rb",
            "europe.json",
            "source/europe/fr.tracking.twkb",
        ):
            with self.subTest(relative=relative):
                decision = ci_changes.path_inputs([ci_paths.REGION_TOOLS + relative])
                self.assertTrue(decision.run_region_check)
                self.assertTrue(decision.run_boundary_tests)

    def test_boundary_inputs_select_the_fixture_suite(self):
        for path in (
            "Apple/Apps/Where/RegionKit/Tools/Boundaries/Sources/convert_boundaries.py",
            "Apple/Apps/Where/RegionKit/Tools/Boundaries/Tests/test_tracking_accuracy.py",
            "Apple/Apps/Where/RegionKit/Tools/Boundaries/requirements-boundaries.txt",
            ".github/workflows/ci.yml",
            ".mise.toml",
            "Tools/CI/Sources/ci_changes.py",
        ):
            with self.subTest(path=path):
                self.assertTrue(ci_changes.path_inputs([path]).run_boundary_tests)

    def test_removing_a_boundary_input_from_its_directory_runs_the_suite(self):
        original = (
            "Apple/Apps/Where/RegionKit/Tools/Boundaries/Sources/tracking_accuracy.py"
        )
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
        old, new = repository.raw_changes(records)
        self.assertEqual(os.fsencode(old[0]), b"old\xff\nname.md")
        self.assertEqual(old[1], (b"100755", b"000000"))
        self.assertFalse(repository.regular_modes(old[1]))
        self.assertTrue(repository.regular_modes(new[1]))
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

    def command(self, head, *, base=None, checkout=None, force=False, status=0):
        result = subprocess.run(
            [
                sys.executable,
                "-m",
                "Tools.CI.Sources.ci_changes",
                "--event",
                "pull_request",
                "--base",
                self.repo.base if base is None else base,
                "--head",
                head,
                "--checkout",
                head if checkout is None else checkout,
                *(["--force"] if force else []),
            ],
            cwd=self.repo.root,
            capture_output=True,
            text=True,
            env={**os.environ, "PYTHONDONTWRITEBYTECODE": "1"},
        )
        self.assertEqual(result.returncode, status, result.stderr)
        return result

    def test_command_emits_github_output_and_diagnostic_separately(self):
        self.repo.write("README.md", "Revised docs\n")
        result = self.command(self.repo.commit())
        outputs = dict(line.split("=", 1) for line in result.stdout.splitlines())
        self.assertEqual(outputs.pop("selection"), "documentation")
        self.assertEqual(outputs.pop("tla_specs"), "")
        self.assertEqual(outputs.pop("tool_groups"), "all")
        self.assertEqual(set(outputs.values()), {"false"})
        self.assertIn("complete PR diff", result.stderr)

    def test_command_refuses_to_clear_unknown_models_without_safe_discovery(self):
        result = self.command(self.repo.base, base="", status=1)
        self.assertEqual(result.stdout, "")
        self.assertIn("No models found", result.stderr)

    def test_verification_requires_complete_consistent_outputs_and_model_outcome(self):
        tree = self.repo.git("rev-parse", "HEAD^{tree}")

        def verify(outputs, result):
            stdout, stderr = io.StringIO(), io.StringIO()
            with (
                patch.object(
                    ci_changes, "repository_root", return_value=self.repo.root
                ),
                patch.dict(
                    os.environ,
                    CI_BASE_SHA=self.repo.base,
                    CI_HEAD_SHA=self.repo.base,
                    GITHUB_SHA=self.repo.base,
                    CI_DECISION=json.dumps(outputs),
                    CI_MODEL_RESULT=result,
                    GITHUB_EVENT_NAME="pull_request",
                ),
                patch.object(ci_changes, "classify_diff", return_value=decision),
                contextlib.redirect_stdout(stdout),
                contextlib.redirect_stderr(stderr),
            ):
                status = ci_changes.main(["--verify"])
            self.assertEqual(stdout.getvalue(), "")
            self.assertEqual(bool(stderr.getvalue()), bool(status))
            return status

        for decision in (
            ci_changes.full(""),
            ci_changes.Decision("native", "", ("A", "B")),
            ci_changes.Decision("sites", ""),
            ci_changes.Decision("tools", ""),
            ci_changes.Decision("architecture", ""),
            ci_changes.Decision("tools", "", ("Run",)),
            ci_changes.Decision("independent", "", ("Run",)),
            ci_changes.Decision("review", ""),
            ci_changes.Decision("documentation", ""),
            ci_changes.Decision("reused", ""),
        ):
            with self.subTest(selection=decision.selection):
                outputs = decision.outputs() | {"tree": tree}
                result = "success" if decision.tla_specs else "skipped"
                self.assertEqual(verify(outputs, result), 0)
                self.assertEqual(verify(outputs | {"run_unknown": "true"}, result), 1)
                self.assertEqual(verify(outputs | {"violation": "true"}, result), 1)
                self.assertEqual(verify(outputs | {"tree": "0" * 40}, result), 1)
                for field in outputs:
                    missing = outputs.copy()
                    del missing[field]
                    self.assertEqual(verify(missing, result), 1)
                for failure in ("", "failure", "cancelled", "timed_out"):
                    self.assertEqual(verify(outputs, failure), 1)
                changed = "true" if outputs["run_lint"] == "false" else "false"
                self.assertEqual(verify(outputs | {"run_lint": changed}, result), 1)
        for names in ("A  B", "B A", "A A", "--list", "../A", "A\nB", ""):
            self.assertEqual(verify(outputs | {"tla_specs": names}, "success"), 1)
