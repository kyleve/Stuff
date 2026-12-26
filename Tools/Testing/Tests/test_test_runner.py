import io
import json
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import patch

from Tools.Tests.Support.model_fixture import write_model
from Tools.Tests.Support.selection_command import SelectionCommandFixture


from Tools.Testing.Sources.test_runner import (
    ProgressReporter,
    affected_bundles,
    execution_checks,
    failure_report,
    grouped_filters,
    main,
    snapshot_bundles,
)


class Clock:
    def __init__(self):
        self.now = 0.0

    def __call__(self):
        return self.now


class TestRunnerTests(unittest.TestCase):
    def test_full_execution_keeps_model_work_when_host_checks_are_delegated(self):
        report = {
            "mode": "full",
            "fallback_reason": "unavailable history",
            "explanation": {"violation": False},
            "selected": ["UITests"],
            "tla_specs": ["A", "B"],
            "host_tests": ["MrReviewHostTests"],
            "reasons": {"MrReviewHostTests": ["unavailable history"]},
            "independent_checks": ["architecture", "attribution"],
        }
        with (
            patch(
                "Tools.Testing.Sources.test_runner.repository_selection",
                return_value=report,
            ),
            patch("sys.stdout", io.StringIO()) as output,
            patch("sys.stderr", io.StringIO()) as diagnostics,
        ):
            self.assertEqual(
                0, main(["selection", "--format", "execution", "--skip-host-tests"])
            )
        self.assertEqual(
            "tla:A\ntla:B\ncheck:architecture\n--everything\n", output.getvalue()
        )
        self.assertEqual("warning: unavailable history\n", diagnostics.getvalue())

    def test_local_tool_checks_distinguish_proven_empty_from_uncertainty(self):
        tools = {
            "empty": True,
            "groups": [],
            "required": [],
            "fallback": [],
            "inventory": {"Reports": ["python"]},
        }
        report = {
            "mode": "affected",
            "explanation": {"tools": tools},
            "independent_checks": [
                "Python tool tests",
                "tool groups",
                "Ruby tool tests",
                "region:gis",
                "region:gis",
            ],
        }
        self.assertEqual(["check:region:gis"], list(execution_checks(report)))
        tools["fallback"] = ["Cannot recover reader graph"]
        self.assertEqual(
            ["check:tool groups", "check:region:gis"], list(execution_checks(report))
        )

    def test_local_publication_is_a_single_group_even_for_a_site_only_change(self):
        info = {"web": {"integrations": ["python:group:Pages"]}}
        report = {"explanation": info, "independent_checks": ["site Web/Guide"]}
        self.assertEqual(
            list(execution_checks(report)),
            ["check:tool groups", "group:Pages", "check:site Web/Guide"],
        )
        info["web"] = {"elsewhere": ["python:group:Pages", "mosaic:eslint"]}
        report["independent_checks"].append("architecture")
        self.assertEqual(
            list(execution_checks(report)),
            [
                "check:tool groups",
                "group:Pages",
                "check:site Web/Guide",
                "check:architecture",
            ],
        )
        report["independent_checks"].remove("architecture")
        report["independent_checks"].append("tool groups")
        info["baseline"] = "full"
        self.assertEqual(
            list(execution_checks(report)),
            ["check:tool groups", "check:site Web/Guide"],
        )

    def test_local_sites_distinguish_empty_assignments_from_lost_evidence(self):
        from Tools.Testing.Selection.Sources.test_selection import local_site_checks

        sites = {"fourth": {"path": "Web/Fourth"}}
        empty = {"full": False, "sites": []}
        guide = {"Web/InstallerKit/AGENTS.md": {"kind": "documentation"}}
        self.assertEqual(set(), local_site_checks(sites, empty, guide))
        self.assertEqual({"site Web/Fourth"}, local_site_checks(sites, None, guide))

        # Malformed workspace data can hide even the renderer's registration.
        renderer = {"Web/InstallerKit/src/data.ts": {"generated": "installer HTML"}}
        self.assertEqual(
            {"site Web/InstallerKit"}, local_site_checks({}, None, renderer)
        )

    def test_local_checks_accept_only_registered_commands(self):
        from Tools.CI.Sources.ci_paths import REGION_COMMANDS
        from Tools.CI.Sources.ci_observation import tool_checks

        with (
            patch("os.execvp") as launch,
            patch("sys.stdout", io.StringIO()),
            patch("sys.stderr", io.StringIO()),
        ):
            for key in (
                "region:gis",
                "region:offline",
                "snapshot-shards:check",
                "npm:stuff-web-tooling:test:lint",
            ):
                command = (REGION_COMMANDS | tool_checks("all"))[key]
                self.assertEqual(main(["local-check", key]), 0)
                launch.assert_called_once_with(command[0], command)
                launch.reset_mock()
            with self.assertRaises(SystemExit):
                main(["local-check", "region:unknown"])
            launch.assert_not_called()

    def test_grouped_filters_keep_the_owner_of_each_module_and_nested_test(self):
        from Tools.Testing.Sources.grouped_tests import GroupedTestSuites

        suites = GroupedTestSuites(
            bundles={"CoreTests", "UITests"},
            owners={"Writes": "CoreTests", "Reads": "CoreTests", "Views": "UITests"},
        )
        self.assertEqual(
            grouped_filters(
                [
                    "CoreTests",
                    "UITests/Views/Nested/works()",
                    "CoreTests/Writes/Nested",
                    "HostTests/Separate",
                    "CoreTests/Reads",
                ],
                suites,
            ),
            [
                "GroupedLibraryTests/Reads",
                "GroupedLibraryTests/Writes",
                "GroupedLibraryTests/Views/Nested/works()",
                "GroupedLibraryTests/Writes/Nested",
                "HostTests/Separate",
            ],
        )
        with self.assertRaisesRegex(ValueError, "CoreTests has no grouped test suite"):
            grouped_filters(["CoreTests/Views"], suites)

    def test_affected_bundles_follows_package_dependents_and_test_ownership(self):
        package = {
            "targets": [
                {"name": "Core", "path": "Shared/Core/Sources", "dependencies": []},
                {
                    "name": "UI",
                    "path": "Shared/UI/Sources",
                    "dependencies": [{"target": ["Core"]}],
                },
            ]
        }
        project = self.project_with_bundles(
            [
                ("CoreTests", "Shared/Core/Tests", "Core"),
                ("UITests", "Shared/UI/Tests", "UI"),
            ]
        )

        self.assertEqual(
            affected_bundles(["Shared/Core/Sources/Value.swift"], package, project),
            ["CoreTests", "UITests"],
        )
        self.assertEqual(
            affected_bundles(["Shared/Core/Tests/ValueTests.swift"], package, project),
            ["CoreTests"],
        )

    def test_affected_bundles_overselects_global_paths_and_rejects_short_parse(self):
        project = self.project_with_bundles([])
        selected = affected_bundles(["Apps/Project.swift"], {"targets": []}, project)
        self.assertEqual(len(selected), 15)

        selected = affected_bundles([".xcode-version"], {"targets": []}, project)
        self.assertEqual(len(selected), 15)

        with self.assertRaisesRegex(ValueError, "has no target declarations"):
            affected_bundles(["Apps/Project.swift"], {"targets": []}, "")

    def test_empty_affected_input_does_not_invoke_swift_package_manager(self):
        with (
            patch("sys.stdin", io.StringIO("")),
            patch("Tools.Testing.Sources.test_runner.subprocess.run") as run,
        ):
            self.assertEqual(main(["affected-bundles"]), 0)
        run.assert_not_called()

    def test_progress_uses_images_without_a_cached_test_total(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            output = io.StringIO()
            reporter = ProgressReporter(
                heartbeat=0,
                status_path=None,
                counts_path=root / "counts.json",
                scheme="Snapshots",
                is_terminal=False,
                count_images=True,
                output=output,
                clock=Clock(),
            )

            reporter.consume('SNAPSHOT_TIMING {"id":"one"}')

            self.assertIn("1 images", output.getvalue())

    def test_progress_counts_named_parameterized_and_known_issue_tests_once(self):
        with tempfile.TemporaryDirectory() as directory:
            output = io.StringIO()
            counts = Path(directory) / "counts.json"
            reporter = ProgressReporter(
                heartbeat=0,
                status_path=None,
                counts_path=counts,
                scheme="Unit",
                is_terminal=False,
                count_images=False,
                output=output,
                clock=Clock(),
            )
            reporter.run(
                [
                    '◇ Suite "Readable suite" started.',
                    '◇ Test "Stores the wrapped value" started.',
                    '✔ Test "Stores the wrapped value" passed after 0.001 seconds.',
                    "\u200b✔ Test values(_:) with 200 test cases passed after 0.064 seconds.",
                    "━ Test expectedIssue() passed after 0.075 seconds with 1 known issue.",
                    "\u200b━ Test retry(_:) with 2 test cases passed after 0.069 seconds with 2 known issues.",
                    '✘ Test "Reports a failure" failed after 0.001 seconds.',
                    '\u200b➜ Test manualProbe() skipped: "Opt-in probe."',
                    "✔ Test run with 6 tests in 1 suite passed after 0.2 seconds.",
                ]
            )

            self.assertEqual(reporter.tests, 5)
            self.assertEqual(reporter.failures, 1)
            self.assertIn('"Readable suite"/"Reports a failure"', output.getvalue())
            self.assertIn("5 tests", output.getvalue())
            self.assertEqual(json.loads(counts.read_text()), {"tests": 5, "images": 0})

    def test_retry_diagnostics_are_visible_without_counting_as_tests_or_images(self):
        with tempfile.TemporaryDirectory() as directory:
            output = io.StringIO()
            reporter = ProgressReporter(
                heartbeat=0,
                status_path=None,
                counts_path=Path(directory) / "counts.json",
                scheme="Snapshots",
                is_terminal=False,
                count_images=True,
                output=output,
                clock=Clock(),
            )
            lines = [
                "SNAPSHOT_RETRY example: attempt 1/3 failed: settle timeout; retrying attempt 2/3",
                "SNAPSHOT_RETRY example: recovered on attempt 2/3",
            ]
            for line in lines:
                reporter.consume(line)
                self.assertIn(line, output.getvalue())
            self.assertEqual(reporter.tests, 0)
            self.assertEqual(reporter.images, 0)
            self.assertEqual(reporter.failures, 0)
            reporter.consume('SNAPSHOT_TIMING {"id":"example"}')
            reporter.consume("✔ Test example() passed after 1.0 seconds")
            self.assertEqual(reporter.images, 1)
            self.assertEqual(reporter.tests, 1)
            self.assertEqual(reporter.failures, 0)

    def test_progress_passes_through_flyover_export_status(self):
        with tempfile.TemporaryDirectory() as directory:
            output = io.StringIO()
            reporter = ProgressReporter(
                heartbeat=15,
                status_path=None,
                counts_path=Path(directory) / "counts.json",
                scheme="Snapshots",
                is_terminal=False,
                count_images=False,
                output=output,
                clock=Clock(),
            )

            reporter.consume("FLYOVER_EXPORT 37/110 Locations / Empty / phone-light")

            self.assertIn(
                "FLYOVER_EXPORT 37/110 Locations / Empty / phone-light",
                output.getvalue(),
            )

    def test_progress_keeps_cached_test_count_labeled_as_tests(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            counts = root / "counts.json"
            counts.write_text(json.dumps({"tests": 34, "images": 0}))
            output = io.StringIO()
            reporter = ProgressReporter(
                heartbeat=0,
                status_path=None,
                counts_path=counts,
                scheme="Snapshots",
                is_terminal=False,
                count_images=True,
                output=output,
                clock=Clock(),
            )

            reporter.consume('SNAPSHOT_TIMING {"id":"one"}')

            self.assertIn("0/34 tests", output.getvalue())
            self.assertNotIn("images", output.getvalue())

    def test_progress_ignores_schema_shifted_cached_count_fields(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            counts = root / "counts.json"
            counts.write_text(json.dumps({"tests": "34", "images": [9]}))
            output = io.StringIO()
            reporter = ProgressReporter(
                heartbeat=0,
                status_path=None,
                counts_path=counts,
                scheme="Unit",
                is_terminal=False,
                count_images=False,
                output=output,
                clock=Clock(),
            )

            reporter.consume("✔ Test works() passed after 0.001 seconds")

            self.assertIn("1 tests", output.getvalue())
            self.assertNotIn("/34", output.getvalue())

    def test_progress_drops_a_stale_total_after_the_run_exceeds_it(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            counts = root / "counts.json"
            counts.write_text(json.dumps({"tests": 1, "images": 0}))
            output = io.StringIO()
            reporter = ProgressReporter(
                heartbeat=0,
                status_path=root / "missing" / "status.txt",
                counts_path=counts,
                scheme="Unit",
                is_terminal=False,
                count_images=False,
                output=output,
                clock=Clock(),
            )

            for name in ("first()", "second()"):
                reporter.consume(f"◇ Test {name} started")
                reporter.consume(f"✔ Test {name} passed after 0.001 seconds")

            self.assertIn("2 tests", output.getvalue())
            self.assertNotIn("2/1", output.getvalue())

    def test_terminal_progress_redraws_in_place(self):
        with tempfile.TemporaryDirectory() as directory:
            output = io.StringIO()
            reporter = ProgressReporter(
                heartbeat=15,
                status_path=None,
                counts_path=Path(directory) / "counts.json",
                scheme="Unit",
                is_terminal=True,
                count_images=False,
                output=output,
                clock=Clock(),
            )

            reporter.consume("◇ Test works() started")

            self.assertIn("\r\033[K", output.getvalue())
            self.assertIn("works()", output.getvalue())

    def test_progress_marks_an_empty_filter_and_clears_it_after_tests_run(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            counts = root / "counts.json"
            output = io.StringIO()
            empty = ProgressReporter(
                heartbeat=15,
                status_path=None,
                counts_path=counts,
                scheme="Unit",
                is_terminal=False,
                count_images=False,
                output=output,
                clock=Clock(),
            )
            empty.finish()
            self.assertTrue(Path(str(counts) + ".empty").exists())
            self.assertIn("this run matched no tests", output.getvalue())

            passing = ProgressReporter(
                heartbeat=0,
                status_path=None,
                counts_path=counts,
                scheme="Unit",
                is_terminal=False,
                count_images=False,
                output=io.StringIO(),
                clock=Clock(),
            )
            passing.consume("◇ Test works() started")
            passing.consume("✔ Test works() passed after 0.001 seconds")
            passing.finish()
            self.assertFalse(Path(str(counts) + ".empty").exists())
            self.assertEqual(json.loads(counts.read_text()), {"tests": 1, "images": 0})

    def test_failure_report_preserves_suite_level_rerun_identifier(self):
        document = {
            "testNodes": [
                {
                    "nodeType": "Unit test bundle",
                    "name": "CoreTests",
                    "children": [
                        {
                            "nodeType": "Test Suite",
                            "name": "ValueTests",
                            "children": [
                                {
                                    "nodeType": "Test Case",
                                    "name": "fails()",
                                    "result": "Failed",
                                }
                            ],
                        }
                    ],
                }
            ]
        }

        report = failure_report(document, "/tmp/tests.xcresult")

        self.assertIn("CoreTests/ValueTests/fails()", report)
        self.assertIn("./test --only 'CoreTests/ValueTests'", report)
        self.assertIn("Result bundle: /tmp/tests.xcresult", report)

        bundle = document["testNodes"][0]
        bundle["name"] = "GroupedLibraryTests"
        suite = bundle["children"][0]
        suite["name"] = "Displayed title"
        for suite_path in ("ValueTests", "ValueTests/Nested", "ValueTests.Nested"):
            with self.subTest(suite_path=suite_path):
                suite["children"][0]["nodeIdentifier"] = f"{suite_path}/fails()"
                with patch(
                    "Tools.Testing.Sources.grouped_tests.GroupedTestSuites.from_repository"
                ) as load:
                    load.return_value.owners = {"ValueTests": "CoreTests"}
                    report = failure_report(document, "/tmp/grouped.xcresult")
                self.assertIn("CoreTests/Displayed title/fails()", report)
                self.assertIn(f"./test --only 'CoreTests/{suite_path}'", report)

    def test_failed_file_scope_case_reruns_only_the_original_function(self):
        from Tools.Testing.Sources.grouped_tests import GroupedTestSuites

        document = {
            "testNodes": [
                {
                    "nodeType": "Unit test bundle",
                    "name": "GroupedLibraryTests",
                    "children": [
                        {
                            "nodeType": "Test Case",
                            "name": "standalone()",
                            "nodeIdentifier": "standalone()",
                            "result": "Failed",
                        }
                    ],
                }
            ]
        }
        inventory = GroupedTestSuites({"CoreTests"}, {"standalone()": "CoreTests"})
        with patch.object(
            GroupedTestSuites, "from_manifest_or_repository", return_value=inventory
        ):
            report = failure_report(document, "/tmp/grouped.xcresult")
        self.assertIn("./test --only 'CoreTests/standalone()'", report)
        self.assertEqual(
            grouped_filters(["CoreTests/standalone()"], inventory),
            ["GroupedLibraryTests/standalone()"],
        )

    def test_discovers_snapshot_bundles(self):
        project = """
            // unitTests(name: "OldSnapshotTests", sources: .paths([]))
            unitTests(name: "WhereUISnapshotTests", sources: .paths(["//Where/SnapshotTests/**"])),
            unitTests(name: "CoreTests", sources: .paths(["//Core/Tests/**"])),
        """
        self.assertEqual(snapshot_bundles(project), ["WhereUISnapshotTests"])

    def project_with_bundles(self, leading):
        bundles = list(leading)
        while len(bundles) < 15:
            index = len(bundles)
            bundles.append(
                (f"Dummy{index}Tests", f"Dummy/{index}/Tests", f"Dummy{index}")
            )
        windows = []
        for name, sources, product in bundles:
            windows.append(
                "\n".join(
                    [
                        "        unitTests(",
                        f'            name: "{name}",',
                        f'            sources: .paths(["//{sources}/**"]),',
                        f'            productDependency: "{product}"',
                        "        ),",
                    ]
                )
            )
        helper = """
func unitTests() -> Target {
    var dependencies: [TargetDependency] = [.external(name: productDependency),]
    for product in extraPackageProducts {
        dependencies.append(.external(name: product))
    }
    return .target(name: name, dependencies: dependencies)
}
"""
        return helper + "\n".join(windows)


class ModuleSelectionTests(SelectionCommandFixture):
    def test_widening_keeps_local_web_checks_once_per_site(self):
        self.write("Web/InstallerKit/src/data.ts", "export const value = 1")
        report = self.preview()
        self.assertEqual(
            ["site Web/InstallerKit"],
            [
                check
                for check in report["independent_checks"]
                if check.startswith("site ")
            ],
        )
        workspaces = json.loads((self.root / "package.json").read_text())["workspaces"]
        for path in (
            ".mise.toml",
            "Tools/InstallerKit/Sources/installer_setup.py",
            "Tools/InstallerKit/Distribution/Sources/installer_setup.py",
        ):
            with self.subTest(path=path):
                self.write(path, "value = 2")
                mixed = self.preview()
                web = mixed["explanation"]["web"]
                self.assertTrue(web["fallback"])
                self.assertTrue(web["worker"]["browser_workspaces"])
                self.assertCountEqual(
                    ["site " + site for site in workspaces],
                    [
                        check
                        for check in mixed["independent_checks"]
                        if check.startswith("site ")
                    ],
                )
                self.assertLessEqual(
                    set(report["independent_checks"]), set(mixed["independent_checks"])
                )
                (self.root / path).unlink()

        self.write(".mise.toml", "value = 2")
        self.assertFalse(
            any(
                check.startswith("site ")
                for check in self.preview("--skip-host-tests")["independent_checks"]
            )
        )
        result = self.fixture.run("test", "--base", "base", "--no-generate")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("global test/build input: .mise.toml", result.stderr)
        commands = self.fixture.command_log()
        for site in workspaces:
            self.assertEqual(1, commands.count(f"check --workspace {site}"))
            self.assertEqual(1, commands.count(f"test:unit --workspace {site}"))
        self.assertNotIn("test:browser", commands)
        self.assertIn("-scheme StuffSnapshotTests", commands)

    def test_flyover_command_leaves_units_to_the_selected_site(self):
        self.write(
            "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh",
            'echo "shell units delegated: $FLYOVER_UNITS_IN_WEB_JOB"\n',
        )
        self.git("add", ".")
        self.git("commit", "-qm", "Install the Flyover shell fixture")
        self.write("Web/Flyover/src/main.ts", "export const example = 1")
        result = self.fixture.run("test", "--base", "HEAD")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertEqual(1, result.stdout.count("shell units delegated: true"))
        commands = self.fixture.command_log()
        self.assertEqual(1, commands.count("check --workspace Web/Flyover"))
        self.assertEqual(1, commands.count("test:unit --workspace Web/Flyover"))

    def test_site_edits_alone_also_run_their_tool_readers(self):
        site = "Web/Flyover/tests/geometry.test.ts"
        self.write(site, "export const point = 1")
        self.write("Tools/Tests/README.md", "Shared fixtures")
        self.write(
            "Tools/Flyover/Tests/test_geometry.py",
            "import unittest\nclass Cases(unittest.TestCase):\n    def test_geometry(self): print('checked geometry')\n",
        )
        self.write(
            "Tools/Other/Tests/test_broken.py", "raise RuntimeError('unrelated group')"
        )
        self.git("add", ".")
        self.git("commit", "-qm", "Web geometry and its tool reader")
        self.write(site, "export const point = 2")
        report = self.preview("--base", "HEAD")
        self.assertIn("tool groups", report["independent_checks"])
        self.assertEqual(["Flyover"], report["explanation"]["tools"]["groups"])
        result = self.fixture.run("test", "--base", "HEAD")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertEqual(1, result.stdout.count("checked geometry"))

    def test_local_group_and_site_union_runs_both_languages_once(self):
        source = "Tools/Reports/Sources/amount.py"
        site = "Web/InstallerKit/tests/sample.test.ts"
        self.write("Tools/Tests/README.md", "Shared fixtures")
        self.write(source, "value = 1")
        self.write(site, "export const example = 1")
        self.write(
            "Tools/Reports/Tests/test_amount.py",
            "import unittest\nfrom Tools.Reports.Sources.amount import value\n"
            "class Amount(unittest.TestCase):\n    def test_amount(self): print('verified amount', value)\n",
        )
        self.write("Tools/Reader/Tests/weekly_test.rb", f'File.read("{source}")')
        self.write(
            "Tools/Other/Tests/test_broken.py", "raise RuntimeError('unrelated group')"
        )
        self.git("add", ".")
        self.git("commit", "-qm", "Mixed language consumers and workspace")
        self.write(source, "value = 2")
        for mixed in (False, True):
            if mixed:
                self.write(site, "export const example = 2")
            report = self.preview("--base", "HEAD")
            self.assertEqual(
                ["Reader", "Reports"], report["explanation"]["tools"]["groups"]
            )
            self.assertEqual(
                mixed, "site Web/InstallerKit" in report["independent_checks"]
            )
        for mixed in (True, False):
            if not mixed:
                self.write(site, "export const example = 1")
            self.fixture.log.write_text("")
            result = self.fixture.run("test", "--base", "HEAD")
            self.assertEqual(0, result.returncode, result.stdout + result.stderr)
            self.assertEqual(1, result.stdout.count("verified amount 2"))
            commands = self.fixture.command_log()
            self.assertEqual(1, commands.count("weekly_test.rb"))
            self.assertEqual(
                int(mixed), commands.count("check --workspace Web/InstallerKit")
            )
            self.assertEqual(
                int(mixed), commands.count("test:unit --workspace Web/InstallerKit")
            )
            self.assertNotIn("xcodebuild", commands)
            self.assertNotIn("discovered helper tests", result.stdout)

    def test_new_product_needs_only_package_and_project_declarations(self):
        package_file = self.root / "package-fixture.json"
        package = json.loads(package_file.read_text())
        package["targets"].append(
            {"name": "Places", "path": "Shared/Places/Sources", "dependencies": []}
        )
        package["products"].append({"name": "PlacesKit", "targets": ["Places"]})
        ui = next(target for target in package["targets"] if target["name"] == "UI")
        ui["dependencies"].append({"product": ["PlacesKit"]})
        package_file.write_text(json.dumps(package))
        project = self.root / "Tests/Project.swift"
        project.write_text(
            project.read_text().replace(
                "targets: addingGroupedLibraryTests(to: [",
                """targets: addingGroupedLibraryTests(to: [
        unitTests(
            name: "PlaceLookupTests",
            productDependency: "PlacesKit",
            sources: .paths(["//Shared/Places/Tests/**"])
        ),""",
            )
        )
        self.git("add", "package-fixture.json", "Tests/Project.swift")
        self.git("commit", "-qm", "Register Places and its existing UI consumer")
        self.write("Shared/Places/Tests/Lookup.swift", "unit test")
        self.assertEqual(
            ["PlaceLookupTests"], self.preview("--base", "HEAD")["selected"]
        )

        self.write("Shared/Places/Sources/Search.swift", "production code")
        report = self.preview("--base", "HEAD")
        self.assertEqual(
            ["AppTests", "PlaceLookupTests", "UISnapshotTests", "UITests"],
            report["selected"],
        )
        self.assertEqual(
            ["Shared/Places/Sources/Search.swift"], report["reasons"]["AppTests"]
        )
        result = self.fixture.run("test", "--base", "HEAD")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        for bundle in report["selected"]:
            self.assertIn("-only-testing:" + bundle, self.fixture.command_log())
        self.assertNotIn("-only-testing:CoreTests", self.fixture.command_log())


class AffectedModelCommandTests(SelectionCommandFixture):
    def test_pinned_preview_reads_historical_models_without_executing_them(self):
        old = write_model(self.root, "Archived")
        self.git("add", "Specifications")
        self.git("commit", "-qm", "Add a model at a historical revision")
        shutil.rmtree(old)
        write_model(self.root, "Local")
        report = self.preview("--head", "HEAD")
        self.assertEqual(["Archived"], report["tla_specs"])
        self.assertIn(
            "Specifications/Where/Archived/Archived.tla",
            report["tla_reasons"]["Archived"],
        )
        self.assertEqual(["Local"], self.preview()["tla_specs"])
        fallback = self.preview("--head", "HEAD", "--base", "missing")
        self.assertEqual("full", fallback["mode"])
        self.assertEqual(["Archived"], fallback["tla_specs"])
        invalid = self.fixture.run("test", "--dry-run", "--head", "missing")
        self.assertNotEqual(0, invalid.returncode)
        self.assertIn("preview head", invalid.stderr)
        self.assertNotIn("tla-check", self.fixture.command_log())

    def test_edited_checker_selects_every_existing_model_even_on_a_full_run(self):
        for name in ("Replay", "Capture"):
            write_model(self.root, name)
        self.git("add", "Specifications")
        self.git("commit", "-qm", "Two unchanged models")
        with (self.root / "tla-check").open("a") as checker:
            checker.write("# edited runner\n")
        report = self.preview("--base", "HEAD")
        self.assertEqual("full", report["mode"])
        self.assertEqual(["Capture", "Replay"], report["tla_specs"])
        result = self.fixture.run(
            "test", "--base", "HEAD", "--skip-architecture", "--skip-host-tests"
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        commands = self.fixture.command_log()
        self.assertEqual(1, commands.count("tla-check"))
        self.assertIn("tla-check [--] [Capture] [Replay]", commands)
        self.assertIn("-scheme Stuff-iOS-FullTests", commands)

    def test_model_only_runs_one_validated_command_without_a_simulator(self):
        for name in ("Replay", "Capture"):
            write_model(self.root, name)
        report = self.preview("--base", "HEAD", "--skip-host-tests")
        self.assertEqual("affected", report["mode"])
        self.assertEqual(["Capture", "Replay"], report["tla_specs"])
        for field in ("selected", "host_tests", "independent_checks"):
            self.assertEqual([], report[field])
        preview = self.fixture.run("test", "--base", "HEAD", "--dry-run")
        self.assertEqual(0, preview.returncode, preview.stderr)
        for name in report["tla_specs"]:
            self.assertIn(name, preview.stdout)
        self.assertNotIn("tla-check", self.fixture.command_log())
        self.assertFalse(self.fixture.test_work.exists())

        result = self.fixture.run("test", "--base", "HEAD")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertEqual("", result.stderr)
        self.assertIn("checker output", result.stdout)
        self.assertIn("No iOS bundles selected", result.stdout)
        self.assertEqual(
            ["tla-check [--] [Capture] [Replay]"],
            [
                line
                for line in self.fixture.command_log().splitlines()
                if line != "swift package dump-package"
            ],
        )

    def test_mixed_run_executes_models_once_and_only_the_affected_bundles(self):
        write_model(self.root, "Capture")
        self.write("Shared/UI/Tests/Support/TestStore.swift", "changed")
        report = self.preview("--base", "HEAD")
        self.assertEqual(["UISnapshotTests", "UITests"], report["selected"])
        self.assertEqual(["Capture"], report["tla_specs"])
        result = self.fixture.run("test", "--base", "HEAD")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        commands = self.fixture.command_log()
        self.assertEqual(1, commands.count("tla-check"))
        self.assertIn("tla-check [--] [Capture]", commands)
        self.assertIn("swift run bumper test .", commands)
        self.assertIn("upgrade_backup_test", commands)
        for name in report["selected"]:
            self.assertIn("-only-testing:" + name, commands)
        self.assertNotIn("-only-testing:CoreTests", commands)

    def test_model_failure_and_interrupt_stop_native_work(self):
        write_model(self.root, "Capture")
        self.write("Shared/UI/Tests/Other.swift", "new")
        for status in ("47", "interrupt"):
            with self.subTest(status=status):
                result = self.fixture.run(
                    "test", "--base", "HEAD", "--skip-host-tests", CHECKER_STATUS=status
                )
                self.assertIn("checker output", result.stdout)
                if status == "47":
                    self.assertEqual(47, result.returncode)
                    self.assertIn("checker failed", result.stderr)
                else:
                    self.assertIn(result.returncode, (-2, 130))
                self.assertNotIn("bumper", self.fixture.command_log())
                self.assertNotIn("xcodebuild", self.fixture.command_log())

    def test_invalid_input_stops_before_checker_or_simulator(self):
        model = write_model(self.root, "Replay")
        (model / "manifest.json").write_text("{}")
        for flags in ([], ["--dry-run", "--json"]):
            with self.subTest(flags=flags):
                result = self.fixture.run("test", "--base", "HEAD", *flags)
                self.assertNotEqual(0, result.returncode)
                self.assertEqual("", result.stdout)
                self.assertIn("manifest.json", result.stderr)
                self.assertNotIn("tla-check", self.fixture.command_log())
                self.assertNotIn("xcodebuild", self.fixture.command_log())

    def test_empty_model_selection_never_invokes_an_unfiltered_checker(self):
        write_model(self.root, "Replay")
        self.git("add", "Specifications")
        self.git("commit", "-qm", "Add unrelated model")
        self.write("Shared/UI/Tests/Other.swift", "new")
        result = self.fixture.run("test", "--base", "HEAD")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertNotIn("tla-check", self.fixture.command_log())
        self.assertIn("-only-testing:UITests", self.fixture.command_log())

    def test_explicit_and_artifact_scopes_leave_models_to_the_caller(self):
        write_model(self.root, "Replay")
        for arguments in (
            ["--base", "HEAD", "--build-artifacts", "output"],
            ["--base", "HEAD", "--test-artifacts", "output"],
            ["--architecture-only"],
            ["UITests"],
            ["--only", "UITests/ValueTests"],
            ["--everything", "--skip-host-tests"],
        ):
            with self.subTest(arguments=arguments):
                result = self.fixture.run("test", *arguments, CHECKER_STATUS="47")
                self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                self.assertNotIn("tla-check", self.fixture.command_log())


if __name__ == "__main__":
    unittest.main()
