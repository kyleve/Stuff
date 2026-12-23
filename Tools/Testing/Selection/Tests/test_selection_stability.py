"""Check which observations may justify a narrower preview."""

import json
from unittest.mock import patch

from Tools import repository
from Tools.Testing.Selection.Sources import test_selection
from Tools.Tests.Support.selection_command import SelectionCommandFixture
from Tools.Tests.Support.model_fixture import write_model


class SelectionStabilityTests(SelectionCommandFixture):
    def setUp(self):
        super().setUp()
        self.root = self.root.resolve()
        package = json.loads((self.root / "package-fixture.json").read_text())
        swift = patch.object(test_selection, "read_package", return_value=package)
        swift.start()
        self.addCleanup(swift.stop)

    def test_cold_selection_does_not_create_its_own_untracked_inputs(self):
        # Put bytecode in the checkout even on Macs with an external cache.
        # Late imports used to invalidate the audit between its two listings.
        self.write("Shared/UI/Tests/Support/TestStore.swift", "// edited")
        for index, arguments in enumerate(
            (
                ("--audit-ownership",),
                ("--explain", "README.md"),
                ("--dry-run", "--base", "HEAD"),
            )
        ):
            with self.subTest(arguments=arguments):
                cache = self.root / f"bytecode-{index}"
                result = self.fixture.run(
                    "test", *arguments, "--json", PYTHONPYCACHEPREFIX=str(cache)
                )
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertFalse(cache.exists())
                self.assertFalse(json.loads(result.stdout).get("fallback_reason"))

    def test_staging_an_existing_untracked_declaration_invalidates_the_audit(self):
        policy = "Tools/.ciconfig"
        self.write(policy, "invalid")
        read = repository.working_bytes

        def stage_during_discovery(path, signature):
            data = read(path, signature)
            if path == self.root / "Apps/Project.swift":
                self.git("add", policy)
            return data

        with (
            patch.object(repository, "working_bytes", stage_during_discovery),
            self.assertRaisesRegex(ValueError, "index changed during selection"),
        ):
            test_selection.audit_ownership(self.root)

        audit = test_selection.audit_ownership(self.root)
        self.assertTrue(audit["violation"])
        self.assertIn(policy, str(audit["errors"]))

    def test_staging_an_import_after_the_diff_invalidates_local_selection(self):
        source = "Tools/Reports/Tests/test_amount.py"
        reader = "Tools/Reader/Tests/test_report.py"
        self.write(source, "# original")
        self.write(reader, "# independent")
        self.write("staged.txt", "from Tools.Reports.Tests import test_amount")
        write_model(self.root, "Baseline")
        self.git("add", ".")
        self.git("commit", "-qm", "Independent groups")
        self.write(source, "# edited")
        blob = self.git("rev-parse", "HEAD:staged.txt")

        def stage_after_diff(*args, **kwargs):
            result = repository.git_changes(*args, **kwargs)
            # Change only the index. Even the working copy timestamps stay put.
            self.git("update-index", "--cacheinfo", f"100644,{blob},{reader}")
            return result

        with patch.object(test_selection, "git_changes", stage_after_diff):
            report = test_selection.repository_selection(self.root, "HEAD", None)
        self.assertEqual(report["mode"], "full")
        self.assertIn("changed during selection", report["fallback_reason"])
        self.assertEqual(report["tla_specs"], ["Baseline"])
        fresh = test_selection.repository_selection(self.root, "HEAD", None)
        self.assertIsNone(fresh["fallback_reason"])
        self.assertEqual(
            fresh["explanation"]["tools"]["chains"][source]["group:Reader"],
            [source, reader],
        )

    def test_retry_discards_the_swift_only_diff_before_executing_tools(self):
        from Tools.Testing.Sources.test_runner import execution_checks

        report_path = "Tools/Reports/Tests/test_amount.py"
        self.write(report_path, "# original")
        write_model(self.root, "Baseline")
        self.git("add", ".")
        self.git("commit", "-qm", "Initially unchanged report")
        self.write("Shared/UI/Tests/Support/TestStore.swift", "// modified")

        def after_diff(*args, **kwargs):
            result = repository.git_changes(*args, **kwargs)
            if report_path not in result[0]:
                self.write(report_path, "# new change")
            return result

        with patch.object(test_selection, "git_changes", after_diff):
            report = test_selection.repository_selection(self.root, "HEAD", None)
        self.assertIn(report_path, report["changed_paths"])
        self.assertEqual(report["explanation"]["baseline"], "full")
        checks = list(execution_checks(report))
        self.assertIn("check:tool groups", checks)
        self.assertFalse(any(check.startswith("group:") for check in checks))
        self.assertIn("check:CircleCI helper tests", checks)
        self.assertIn("check:snapshot-shards:check", checks)

    def test_a_second_change_cannot_leave_full_execution_with_stale_models(self):
        write_model(self.root, "Baseline")
        source = "Tools/Reports/Tests/test_amount.py"
        self.write(source, "# original")
        self.git("add", ".")
        self.git("commit", "-qm", "One model")
        self.write(source, "# edited")
        read = repository.working_bytes

        def edit_during_discovery(path, signature):
            data = read(path, signature)
            if path == self.root / source:
                if (self.root / "new_reader.py").exists():
                    write_model(self.root, "Second")
                else:
                    self.write(
                        "new_reader.py", "import Tools.Reports.Tests.test_amount"
                    )
            return data

        with (
            patch.object(repository, "working_bytes", edit_during_discovery),
            self.assertRaisesRegex(ValueError, "changed during selection"),
        ):
            test_selection.repository_selection(self.root, "HEAD", None)
        fresh = test_selection.repository_selection(self.root, "HEAD", None)
        self.assertIn("Second", fresh["tla_specs"])

    def test_pinned_head_still_blocks_when_it_is_also_the_ancestor(self):
        self.write("Tools/.ciconfig", "invalid")
        self.git("add", "Tools")
        self.git("commit", "-qm", "Invalid head")
        self.assert_invalid_policy(
            test_selection.repository_selection(self.root, "HEAD", "HEAD")
        )

    def test_merge_conflict_cannot_hide_a_broken_head_declaration(self):
        self.write("Tools/.ciconfig", '{"version":2,"alsoSuites":["region:gis"]}')
        self.git("add", "Tools")
        self.git("commit", "-qm", "Target policy")
        target = self.git("rev-parse", "HEAD")
        self.git("checkout", "-q", "--detach", "base")
        self.write("Tools/.ciconfig", "invalid")
        self.git("add", "Tools")
        self.git("commit", "-qm", "Incompatible head policy")
        self.assert_invalid_policy(
            test_selection.repository_selection(self.root, target, "HEAD")
        )

    def assert_invalid_policy(self, report):
        self.assertEqual(report["mode"], "full")
        info = report["explanation"]
        self.assertTrue(info["violation"])
        self.assertIn("Tools/.ciconfig", str(info["errors"]))

    def test_site_declaration_reports_the_failed_manifest_and_cause(self):
        self.write(
            "Tools/.ciconfig", '{"version":2,"alsoSuites":["site:stuff-flyover-site"]}'
        )
        manifest = "Web/Flyover/package.json"
        for contents, cause in (
            ("invalid", "Expecting value"),
            ('{"name":"stuff-installer-site"}', "duplicate workspace"),
        ):
            with self.subTest(cause=cause):
                self.write(manifest, contents)
                report = test_selection.repository_selection(self.root, "HEAD", None)
                self.assert_invalid_policy(report)
                errors = str(report["explanation"]["errors"])
                self.assertIn(manifest, errors)
                self.assertIn(cause, errors)
