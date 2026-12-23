import json
import os
import signal
import subprocess
import tempfile
import time
import unittest

from Tools.Tests.Support.xcode_command import XcodeCommandFixture


MACRO_COMMAND = (
    r"(?m)^mise exec -- swift test --package-path \.build/periscope-macro-tests/[a-f0-9]+"
    r" --scratch-path \.build/periscope-macro-tests --force-resolved-versions$"
)


class XcodeCommandContractTests(unittest.TestCase):
    def fixture(self):
        temporary = tempfile.TemporaryDirectory(prefix="stuff-xcode-contract-")
        self.addCleanup(temporary.cleanup)
        return XcodeCommandFixture(temporary.name)

    def test_macro_suite_runs_directly_through_swiftpm(self):
        fixture = self.fixture()

        result = fixture.run("test", "--skip-architecture", "PeriscopeMacrosTests")

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertRegex(fixture.command_log(), MACRO_COMMAND)
        self.assertEqual(1, fixture.command_log().count("swift test "))
        self.assertNotIn("swift build", fixture.command_log())
        self.assertNotIn("xcrun xctest", fixture.command_log())
        self.assertNotIn("xcodebuild ", fixture.command_log())
        self.assertIn(
            "ruby Apple/Shared/CreditKit/Tools/Tests/generate_attribution_test.rb",
            fixture.command_log(),
        )
        self.assertIn(
            "ruby Apple/Apps/Where/Tools/Tests/upgrade_backup_test.rb",
            fixture.command_log(),
        )

    def test_observed_mac_job_leaves_flyover_to_the_web_worker(self):
        fixture = self.fixture()
        shell = fixture.root / "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh"
        shell.parent.mkdir(parents=True)
        fixture._write_executable(shell, "#!/bin/bash\nexit 59\n")
        args = ("test", "--skip-architecture", "PeriscopeMacrosTests")
        self.assertEqual(59, fixture.run(*args).returncode)
        result = fixture.run(
            *args,
            CI_OBSERVE_SUITES="true",
            GITHUB_REPOSITORY="owner/Stuff",
            GITHUB_SHA="fixture-commit",
            GITHUB_JOB="test-macos",
            GITHUB_RUN_ID="42",
            GITHUB_RUN_ATTEMPT="1",
            RUNNER_TEMP=str(fixture.root),
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertNotIn("Testing flyover command", result.stdout)
        rows = (fixture.root / "suite-results.jsonl").read_text().splitlines()
        self.assertCountEqual(
            [json.loads(row)["suite"] for row in rows],
            ["attribution:generator", "backup:upgrader", "PeriscopeMacrosTests"],
        )

    def test_host_regression_failure_fails_the_command(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--skip-architecture",
            "PeriscopeMacrosTests",
            MACRO_TEST_STATUS="47",
        )

        self.assertEqual(47, result.returncode, result.stdout + result.stderr)
        self.assertIn("Failed (exit 47)", result.stdout)
        self.assertIn(
            "Host macro tests",
            (fixture.test_work / "PeriscopeMacrosTests.log").read_text(),
        )

    def test_macro_log_failure_preserves_a_failing_test_status(self):
        for status, expected in ((47, 47), (0, 1)):
            with self.subTest(status=status):
                fixture = self.fixture()
                (fixture.test_work / "PeriscopeMacrosTests.log").mkdir(parents=True)
                result = fixture.run(
                    "test",
                    "--skip-architecture",
                    "PeriscopeMacrosTests",
                    MACRO_TEST_STATUS=str(status),
                )
                self.assertEqual(
                    expected, result.returncode, result.stdout + result.stderr
                )
                self.assertIn("PeriscopeMacrosTests.log", result.stderr)
                self.assertIn(f"Failed (exit {expected})", result.stdout)

    def test_artifact_producer_can_delegate_host_checks_without_dropping_schemes(self):
        for skip_host_tests, macro_status in ((False, 0), (False, 47), (True, 0)):
            with self.subTest(
                skip_host_tests=skip_host_tests, macro_status=macro_status
            ):
                fixture = self.fixture()
                fixture.grouped_modules()
                artifacts = fixture.root / "ci test build"
                arguments = [
                    "--everything",
                    "--skip-architecture",
                    "--no-generate",
                    "--build-artifacts",
                    str(artifacts),
                ]
                if skip_host_tests:
                    arguments.append("--skip-host-tests")

                result = fixture.run(
                    "test",
                    *arguments,
                    MISE_STATUS="127" if skip_host_tests else "0",
                    MACRO_TEST_STATUS=str(macro_status),
                )

                self.assertEqual(
                    macro_status, result.returncode, result.stdout + result.stderr
                )
                manifest = json.loads((artifacts / "manifest.json").read_text())
                self.assertEqual(
                    {"Stuff-iOS-FullTests", "StuffSnapshotTests"},
                    set(manifest["schemes"]),
                )
                self.assertIn(
                    "-destination generic/platform=iOS Simulator", fixture.command_log()
                )
                self.assertNotIn("test-without-building", fixture.command_log())
                if skip_host_tests:
                    self.assertNotIn("mise ", fixture.command_log())
                    self.assertNotIn("swift test", fixture.command_log())
                else:
                    self.assertRegex(fixture.command_log(), MACRO_COMMAND)
                    self.assertIn("generate_attribution_test.rb", fixture.command_log())

    def test_unit_scope_keeps_host_regressions_unless_explicitly_delegated(self):
        for skip_host_tests in (False, True):
            with self.subTest(skip_host_tests=skip_host_tests):
                fixture = self.fixture()
                arguments = [
                    "--all",
                    "--skip-architecture",
                    "--no-generate",
                    "--no-build",
                ]
                if skip_host_tests:
                    arguments.append("--skip-host-tests")

                result = fixture.run(
                    "test", *arguments, MISE_STATUS="127" if skip_host_tests else "0"
                )

                self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                self.assertIn("test-without-building -workspace", fixture.command_log())
                if skip_host_tests:
                    self.assertNotIn("mise ", fixture.command_log())
                    self.assertNotIn("swift test", fixture.command_log())
                else:
                    self.assertIn("generate_attribution_test.rb", fixture.command_log())
                    self.assertIn("upgrade_backup_test.rb", fixture.command_log())
                    self.assertIn(
                        "Apple/Apps/MrReview/Tools/test.rb", fixture.command_log()
                    )
                    self.assertRegex(fixture.command_log(), MACRO_COMMAND)

    def test_explicit_mr_review_host_selection(self):
        fixture = self.fixture()
        result = fixture.run("test", "--skip-host-tests", "MrReviewHostTests")
        self.assertEqual(1, result.returncode)
        self.assertIn("requires host tests", result.stderr)
        self.assertEqual("", fixture.command_log())
        result = fixture.run("test", "--skip-architecture", "MrReviewHostTests")
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertEqual(
            "mise exec -- ruby Apple/Apps/MrReview/Tools/test.rb\n",
            fixture.command_log(),
        )

    def test_mixed_host_and_ios_request_preserves_unrelated_checks(self):
        fixture = self.fixture()
        result = fixture.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "WhereTests",
            "MrReviewHostTests",
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        for expected in (
            "Apple/Apps/MrReview/Tools/test.rb",
            "upgrade_backup_test.rb",
            "generate_attribution_test.rb",
            "-only-testing:WhereTests",
        ):
            self.assertIn(expected, fixture.command_log())

    def test_last_scope_selector_controls_explicit_mr_review_host(self):
        for arguments, host in (
            (["MrReviewHostTests", "--snapshots"], False),
            (["--snapshots", "MrReviewHostTests"], True),
            (["MrReviewHostTests", "--all", "--skip-host-tests"], False),
        ):
            with self.subTest(arguments=arguments):
                fixture = self.fixture()
                result = fixture.run(
                    "test",
                    "--skip-architecture",
                    "--no-generate",
                    "--no-build",
                    *arguments,
                )
                self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                commands = fixture.command_log()
                self.assertEqual(host, "Apple/Apps/MrReview/Tools/test.rb" in commands)
                self.assertEqual(
                    not host, "xcodebuild test-without-building" in commands
                )

    def test_explicit_macro_selection_rejects_disabled_host_tests_before_tools(self):
        for arguments in (
            ("--skip-host-tests", "PeriscopeMacrosTests"),
            ("--test-artifacts", "unused", "PeriscopeMacrosTests"),
        ):
            with self.subTest(arguments=arguments):
                fixture = self.fixture()

                result = fixture.run("test", *arguments)

                self.assertEqual(1, result.returncode)
                self.assertIn(
                    "PeriscopeMacrosTests requires host tests to be enabled",
                    result.stderr,
                )
                self.assertEqual("", fixture.command_log())

    def test_macro_suite_rejects_empty_run_even_if_stale_bundle_exists(self):
        fixture = self.fixture()
        stale = fixture.root / ".build/stale/Products/Debug/PeriscopeMacrosTests.xctest"
        stale.mkdir(parents=True)

        result = fixture.run(
            "test",
            "--skip-architecture",
            "PeriscopeMacrosTests",
            MACRO_TEST_COUNT="0",
        )

        self.assertEqual(1, result.returncode, result.stdout + result.stderr)
        self.assertIn("no tests for PeriscopeMacrosTests", result.stderr)
        self.assertNotIn("xcrun xctest", fixture.command_log())

    def test_missing_macro_pin_is_logged_and_prevents_swiftpm_execution(self):
        fixture = self.fixture()
        (fixture.root / "Package.resolved").write_text('{"pins": []}')

        result = fixture.run("test", "--skip-architecture", "PeriscopeMacrosTests")

        self.assertEqual(1, result.returncode, result.stdout + result.stderr)
        self.assertIn("Expected one swift-syntax pin", result.stdout)
        self.assertIn(
            "Expected one swift-syntax pin",
            (fixture.test_work / "PeriscopeMacrosTests.log").read_text(),
        )
        self.assertNotIn("swift test", fixture.command_log())
        self.assertFalse((fixture.root / ".build/periscope-macro-tests").exists())

    def test_snapshot_run_rejects_a_different_xcode_minor_before_generation(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--snapshots",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            FAKE_XCODE_VERSION="27.1",
            FAKE_XCODE_BUILD="27A5228h",
        )

        self.assertEqual(1, result.returncode, result.stdout + result.stderr)
        self.assertIn(
            f"snapshot tests require Xcode {fixture.expected_xcode_version}",
            result.stderr,
        )
        self.assertNotIn("test-without-building", fixture.command_log())

    def test_snapshot_run_accepts_builds_and_patches_of_the_same_minor(self):
        for version, build in [
            ("27.2", "27B48"),
            ("27.2", "27B52"),
            ("27.2.1", "27B99"),
        ]:
            with self.subTest(version=version, build=build):
                fixture = self.fixture()
                result = fixture.run(
                    "test",
                    "--snapshots",
                    "--skip-architecture",
                    "--no-generate",
                    "--no-build",
                    FAKE_XCODE_VERSION=version,
                    FAKE_XCODE_BUILD=build,
                )
                self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                self.assertIn("test-without-building", fixture.command_log())

    def test_unit_run_does_not_require_the_snapshot_xcode_build(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "CoreTests",
            FAKE_XCODE_VERSION="27.1",
            FAKE_XCODE_BUILD="27A5228h",
        )

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertNotIn("xcodebuild -version", fixture.command_log())

    def test_unit_run_does_not_require_the_flyover_command_fixture(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "CoreTests",
        )

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertNotIn("Testing flyover command", result.stdout)

    def test_artifact_consumer_skips_host_checks_owned_by_a_separate_invocation(self):
        fixture = self.fixture()
        artifacts = fixture.test_artifacts("Stuff-iOS-Tests")
        flyover_fixture = (
            fixture.root / "Apple/Shared/Flyover/Tools/Tests/flyover_test.sh"
        )
        flyover_fixture.parent.mkdir(parents=True)
        fixture._write_executable(flyover_fixture, "#!/bin/bash\nexit 99\n")

        result = fixture.run(
            "test",
            "--all",
            "--skip-architecture",
            "--test-artifacts",
            str(artifacts),
            "--shared",
            MISE_STATUS="127",
        )

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertNotIn("mise ", fixture.command_log())
        self.assertNotIn("Testing flyover command", result.stdout)
        self.assertIn("test-without-building -xctestrun", fixture.command_log())

    def test_grouped_artifacts_expand_module_filters_without_running_other_modules(
        self,
    ):
        fixture = self.fixture()
        fixture.grouped_modules()
        artifacts = fixture.root / "ci-test-build"
        build = fixture.run(
            "test",
            "--all",
            "--no-generate",
            "--skip-architecture",
            "--skip-host-tests",
            "--build-artifacts",
            str(artifacts),
        )
        self.assertEqual(0, build.returncode, build.stdout + build.stderr)
        manifest = json.loads((artifacts / "manifest.json").read_text())
        self.assertEqual(
            {
                "ReadTests": "CoreTests",
                "WriteTests": "CoreTests",
                "ViewTests": "UITests",
            },
            manifest["groupedSuiteOwners"],
        )
        fixture.log.write_text("")
        paths = fixture.root / "selected modules.txt"
        paths.write_text("CoreTests\n")
        result = fixture.run(
            "test",
            "--skip-architecture",
            "--test-artifacts",
            str(artifacts),
            "--only-file",
            str(paths),
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        command = fixture.command_log()
        self.assertIn("test-without-building -xctestrun", command)
        self.assertIn("-only-testing:GroupedLibraryTests/ReadTests", command)
        self.assertIn("-only-testing:GroupedLibraryTests/WriteTests", command)
        self.assertNotIn("-only-testing:GroupedLibraryTests/ViewTests", command)
        self.assertNotIn("xcrun --find swift", command)

        result = fixture.run(
            "test",
            "--skip-architecture",
            "--test-artifacts",
            str(artifacts),
            "--only",
            "CoreTests/ViewTests",
        )
        self.assertNotEqual(0, result.returncode)
        self.assertIn("CoreTests has no grouped test suite", result.stderr)
        self.assertEqual(
            1, fixture.command_log().count("test-without-building -xctestrun")
        )

        # Never map a filtered artifact using suites from a different build.
        del manifest["groupedSuiteOwners"]
        (artifacts / "manifest.json").write_text(json.dumps(manifest))
        result = fixture.run(
            "test",
            "--skip-architecture",
            "--test-artifacts",
            str(artifacts),
            "--only",
            "UITests/ViewTests",
        )
        self.assertNotEqual(0, result.returncode)
        self.assertIn("groupedSuiteOwners", result.stderr)
        self.assertNotIn("xcrun --find swift", fixture.command_log())
        self.assertEqual(
            1, fixture.command_log().count("test-without-building -xctestrun")
        )

    def test_runner_forwards_snapshot_and_flyover_settings_without_resource_paths(self):
        fixture = self.fixture()
        export_directory = str(fixture.root / "Flyover output")
        result = fixture.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "--snapshots",
            "--record",
            "never",
            "--timings",
            "--review",
            SNAPSHOT_SETTLE_TIMEOUT_MULTIPLIER="2",
            FLYOVER_EXPORT_DIRECTORY=export_directory,
        )

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertCountEqual(
            [
                "TEST_RUNNER_SNAPSHOT_RECORD=never",
                "TEST_RUNNER_SNAPSHOT_TIMING=1",
                "TEST_RUNNER_SNAPSHOT_DIFF=1",
                "TEST_RUNNER_SNAPSHOT_SETTLE_TIMEOUT_MULTIPLIER=2",
                f"TEST_RUNNER_FLYOVER_EXPORT_DIRECTORY={export_directory}",
            ],
            [
                line
                for line in fixture.command_log().splitlines()
                if line.startswith("TEST_RUNNER_")
            ],
        )

    def test_test_preserves_xcode_failure_through_the_progress_pipeline(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "CoreTests",
            TEST_STATUS="41",
            XCODE_OUTPUT="failed",
            XCRUN_RESULT="failed",
        )

        self.assertEqual(41, result.returncode, result.stdout + result.stderr)
        self.assertIn("1 tests", result.stdout)
        self.assertIn("1 failed", result.stdout)
        self.assertIn("Failed (exit 41)", result.stdout)

    def test_test_rejects_a_successful_xcode_run_that_matched_zero_tests(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "CoreTests",
            XCODE_OUTPUT="zero",
        )

        self.assertEqual(1, result.returncode, result.stdout + result.stderr)
        self.assertIn("this run matched no tests", result.stdout)

    def test_parameterized_only_selection_is_not_reported_as_empty(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "CoreTests",
            XCODE_OUTPUT="parameterized",
        )

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("1 tests", result.stdout)
        self.assertNotIn("this run matched no tests", result.stdout)

    def test_test_tolerates_unexpected_output_bytes_without_losing_test_counts(self):
        fixture = self.fixture()

        result = fixture.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "CoreTests",
            XCODE_OUTPUT="invalid-bytes",
        )

        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("1 tests", result.stdout)

    def test_test_surfaces_a_progress_process_failure_after_xcode_succeeds(self):
        fixture = self.fixture()
        fixture._write_executable(
            fixture.bin / "python3",
            """#!/bin/bash
if [[ " $* " == *" -m Tools.Testing.Sources.test_runner progress "* ]]; then
  /bin/cat >/dev/null
  exit 52
fi
exec /usr/bin/python3 "$@"
""",
        )

        result = fixture.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "CoreTests",
        )

        self.assertEqual(52, result.returncode, result.stdout + result.stderr)
        self.assertIn("Failed (exit 52)", result.stdout)

    def test_focused_mr_review_builds_only_its_two_schemes(self):
        fixture = self.fixture()
        result = fixture.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "MrReviewCoreTests",
            "MrReviewUITests",
            "MrReviewTests",
            "MrReviewUISnapshotTests",
            "--record",
            "never",
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        log = fixture.command_log()
        for scheme in ("MrReview-iOS-Tests", "MrReviewSnapshotTests"):
            self.assertEqual(log.count(f"-scheme {scheme} "), 2, log)
        self.assertNotIn("-scheme Stuff", log)
        for script in (
            "upgrade_backup_test.rb",
            "generate_attribution_test.rb",
            "Apple/Apps/MrReview/Tools/test.rb",
        ):
            self.assertNotIn(script, log)

    def test_stale_focused_scheme_uses_the_aggregate_without_losing_filters(self):
        fixture = self.fixture()
        scheme = (
            fixture.root
            / "StuffApps.xcworkspace/xcshareddata/xcschemes/MrReview-iOS-Tests.xcscheme"
        )
        scheme.write_text(scheme.read_text().replace("MrReviewTests", "OtherTests"))
        result = fixture.run(
            "test",
            "--skip-architecture",
            "--skip-host-tests",
            "--no-generate",
            "--no-build",
            "--only",
            "MrReviewTests/Links",
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("-scheme Stuff-iOS-Tests ", fixture.command_log())
        self.assertIn("MrReviewTests/Links", fixture.command_log())

    def test_mr_review_retry_preserves_filters_and_mixed_runs_keep_shared_schemes(self):
        for arguments, scheme, identifier in (
            (
                ["--only", "MrReviewTests/Links"],
                "MrReview-iOS-Tests",
                "MrReviewTests/Links",
            ),
            (
                ["--snapshots", "--only", "MrReviewUISnapshotTests/Reader"],
                "MrReviewSnapshotTests",
                "MrReviewUISnapshotTests/Reader",
            ),
            (["MrReviewTests", "CoreTests"], "Stuff-iOS-Tests", "MrReviewTests"),
            (
                ["ExampleSnapshotTests", "MrReviewUISnapshotTests"],
                "StuffSnapshotTests",
                "MrReviewUISnapshotTests",
            ),
        ):
            with self.subTest(arguments=arguments):
                fixture = self.fixture()
                result = fixture.run(
                    "test",
                    "--skip-architecture",
                    "--skip-host-tests",
                    "--no-generate",
                    "--no-build",
                    *arguments,
                )
                self.assertEqual(0, result.returncode, result.stdout + result.stderr)
                log = fixture.command_log()
                self.assertNotIn("build-for-testing", log)
                self.assertIn(f"-scheme {scheme} ", log)
                self.assertIn(f"-only-testing:{identifier}", log)

    def test_mr_review_snapshot_shard_still_uses_aggregate_artifacts(self):
        fixture = self.fixture()
        artifacts = fixture.test_artifacts("StuffSnapshotTests")
        assignment = fixture.root / "assignment.txt"
        assignment.write_text("MrReviewUISnapshotTests/Reader\n")
        result = fixture.run(
            "test",
            "--snapshots",
            "--skip-architecture",
            "--test-artifacts",
            str(artifacts),
            "--only-file",
            str(assignment),
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        log = fixture.command_log()
        self.assertIn("StuffSnapshotTests_fixture.xctestrun", log)
        self.assertIn(f"@{assignment}", log)
        self.assertNotIn("-scheme MrReview", log)

    def test_test_keeps_legacy_last_scope_selector_precedence(self):
        bundles_last = self.fixture()
        result = bundles_last.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "--all",
            "CoreTests",
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("-only-testing:CoreTests", bundles_last.command_log())
        self.assertIn("-scheme Stuff-iOS-Tests", bundles_last.command_log())

        all_last = self.fixture()
        result = all_last.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "CoreTests",
            "--all",
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertNotIn("-only-testing:CoreTests", all_last.command_log())
        self.assertIn("-scheme Stuff-iOS-FullTests", all_last.command_log())

        filtered = self.fixture()
        result = filtered.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "--all",
            "--only",
            "CoreTests/ValueTests",
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("-scheme Stuff-iOS-Tests", filtered.command_log())
        self.assertNotIn("-scheme Stuff-iOS-FullTests", filtered.command_log())
        self.assertIn("-only-testing:CoreTests/ValueTests", filtered.command_log())

        snapshots_last = self.fixture()
        result = snapshots_last.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "--all",
            "--snapshots",
        )
        self.assertEqual(0, result.returncode, result.stdout + result.stderr)
        self.assertIn("-scheme StuffSnapshotTests", snapshots_last.command_log())

    def test_public_usage_errors_do_not_reach_xcode_dependencies(self):
        scenarios = [
            ("test", ("--unknown",)),
            ("test", ("--device",)),
            ("profile", ("--unknown",)),
            ("profile", ("--top",)),
            ("flaky", ("--unknown",)),
            ("flaky", ("--iterations",)),
        ]
        for command, arguments in scenarios:
            with self.subTest(command=command, arguments=arguments):
                fixture = self.fixture()
                result = fixture.run(command, *arguments)

                self.assertNotEqual(0, result.returncode)
                self.assertEqual("", fixture.command_log())

    def test_unlaunchable_xcodebuild_surfaces_shell_compatible_status(self):
        fixture = self.fixture()
        fixture._write_executable(
            fixture.bin / "xcodebuild",
            "#!/missing/interpreter\n",
        )

        result = fixture.run(
            "test",
            "--skip-architecture",
            "--no-generate",
            "--no-build",
            "CoreTests",
        )

        self.assertEqual(126, result.returncode, result.stdout + result.stderr)

    def test_ctrl_c_and_a_closed_output_pipe_leave_no_xcode_processes(self):
        for interruption in ("interrupt", "closed-pipe"):
            with self.subTest(interruption=interruption):
                fixture = self.fixture()
                child_pid = fixture.root / f"{interruption}-xcode.pid"
                grandchild_pid = fixture.root / f"{interruption}-grandchild.pid"
                xcode_exit = fixture.root / f"{interruption}-xcode-exit"
                grandchild_exit = fixture.root / f"{interruption}-grandchild-exit"
                environment = fixture.environment(
                    {
                        "XCODE_OUTPUT": (
                            "hang" if interruption == "interrupt" else "pipe-source"
                        ),
                        "XCODE_PID_FILE": str(child_pid),
                        "XCODE_GRANDCHILD_PID_FILE": str(grandchild_pid),
                        "XCODE_EXIT_MARKER": str(xcode_exit),
                        "XCODE_GRANDCHILD_EXIT_MARKER": str(grandchild_exit),
                        "SIGNAL_CHILD_SCRIPT": str(fixture.root / "signal_child.py"),
                        "SPAWN_GRANDCHILD": "1" if interruption == "interrupt" else "0",
                    }
                )
                process = subprocess.Popen(
                    [
                        str(fixture.root / "test"),
                        "--skip-architecture",
                        "--no-generate",
                        "--no-build",
                        "--heartbeat",
                        "0.05",
                        "CoreTests",
                    ],
                    cwd=fixture.outside,
                    env=environment,
                    stdout=subprocess.PIPE,
                    stderr=subprocess.PIPE,
                    start_new_session=True,
                )
                try:
                    expected_pids = [child_pid]
                    if interruption == "interrupt":
                        expected_pids.append(grandchild_pid)
                    self._wait_until(
                        lambda: all(path.exists() for path in expected_pids)
                    )
                    pids = [int(path.read_text()) for path in expected_pids]
                    if interruption == "interrupt":
                        os.killpg(process.pid, signal.SIGINT)
                    else:
                        process.stdout.close()

                    process.wait(timeout=8)
                    normalized_status = (
                        128 - process.returncode
                        if process.returncode < 0
                        else process.returncode
                    )
                    if interruption == "interrupt":
                        # Every pipeline stage receives SIGINT. The outer shell can
                        # observe SIGPIPE first when a downstream stage exits sooner.
                        self.assertIn(normalized_status, (130, 141))
                        self._wait_until(lambda: grandchild_exit.exists())
                        self.assertEqual(
                            str(signal.SIGINT.value), grandchild_exit.read_text()
                        )
                    else:
                        self.assertNotEqual(0, normalized_status)
                        self._wait_until(lambda: not self._pid_exists(pids[0]))
                finally:
                    if process.poll() is None:
                        os.killpg(process.pid, signal.SIGKILL)
                        process.wait(timeout=5)
                    if process.stdout and not process.stdout.closed:
                        process.stdout.close()
                    if process.stderr and not process.stderr.closed:
                        process.stderr.close()

    def _wait_until(self, predicate, timeout=8):
        deadline = time.monotonic() + timeout
        while time.monotonic() < deadline:
            if predicate():
                return
            time.sleep(0.01)
        self.fail("condition did not become true before the deadline")

    def _pid_exists(self, pid):
        try:
            os.kill(pid, 0)
        except ProcessLookupError:
            return False
        return True

    def test_profile_preserves_test_failure_but_tolerates_report_failure(self):
        fixture = self.fixture()
        failed = fixture.run(
            "profile",
            "--tests-only",
            "--no-snapshots",
            TEST_STATUS="37",
            XCODE_OUTPUT="failed",
        )

        self.assertEqual(37, failed.returncode, failed.stdout + failed.stderr)
        self.assertIn("unit-test leg", failed.stderr)

        malformed = fixture.run(
            "profile",
            "--tests-only",
            "--no-snapshots",
            XCRUN_OUTPUT="malformed",
        )

        self.assertEqual(0, malformed.returncode, malformed.stdout + malformed.stderr)
        self.assertIn("warning: couldn't parse test results", malformed.stderr)
        self.assertIn("PROFILE WALLS", malformed.stdout)

    def test_flaky_treats_test_failures_as_data_and_build_failures_as_fatal(self):
        fixture = self.fixture()
        observations = fixture.run(
            "flaky",
            "--suite-runs",
            "1",
            "--iterations",
            "2",
            "--no-update",
            TEST_STATUS="65",
            XCODE_OUTPUT="failed",
        )

        self.assertEqual(
            0, observations.returncode, observations.stdout + observations.stderr
        )
        self.assertIn("1 flaky test(s) detected", observations.stdout)
        self.assertIn("ide --no-open", fixture.command_log().splitlines())
        self.assertIn("CoreTests/ValueTests/works()", observations.stdout)

        build_failure = fixture.run(
            "flaky",
            "--suite-runs",
            "1",
            "--iterations",
            "2",
            "--no-update",
            BUILD_STATUS="29",
        )

        self.assertEqual(
            29, build_failure.returncode, build_failure.stdout + build_failure.stderr
        )
        self.assertIn("build failed", build_failure.stderr)


if __name__ == "__main__":
    unittest.main()
