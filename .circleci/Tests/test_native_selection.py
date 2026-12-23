"""Exercise the builder handoff and actual JUnit comparison without SwiftPM."""

from contextlib import redirect_stderr, redirect_stdout
from copy import deepcopy
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import selection
from Tools.CI.Sources.ci_circleci_policy import handoff
from Tools.CI.Sources.ci_suites import _native


class SelectionFixture(unittest.TestCase):
    def setUp(self):
        self.setup_result = "checked"
        self.env = {
            "CIRCLECI": "true",
            "GITHUB_ACTIONS": "false",
            "CI_VALIDATED_XCODE": "27.2",
            "CI_VALIDATED_RUNTIME": "27.2",
            "CI_EVENT": "pull_request",
            "CI_VALIDATION_SCOPE": "candidate",
            "CI_REPOSITORY": "owner/repo",
            "CI_PR_NUMBER": "7",
            "CI_HEAD_SHA": "a" * 40,
            "CI_CHECKOUT_SHA": "a" * 40,
            "CI_BASE_SHA": "b" * 40,
            "CI_PIPELINE_ID": "pipeline",
            "CIRCLE_WORKFLOW_ID": "workflow",
            "CIRCLE_WORKFLOW_JOB_ID": "builder",
            "CIRCLE_BUILD_URL": "https://example.test/job",
            "CIRCLE_NODE_INDEX": "0",
            "CIRCLE_NODE_TOTAL": "1",
        }
        self.full = {
            "units": ["AppTests", "OtherTests"],
            "snapshots": ["OneSnapshotTests", "TwoSnapshotTests"],
            "shards": [
                ["OneSnapshotTests/A", "TwoSnapshotTests/B"],
                ["OneSnapshotTests/Intake"],
            ],
        }
        self.report = {
            "format_version": 2,
            "explanation": {"version": 1, "violation": False, "reason": "affected"},
            "comparison": {
                "head_commit": "a" * 40,
                "base_commit": "b" * 40,
                "merge_base": "c" * 40,
                "includes_local_changes": False,
            },
            "mode": "affected",
            "fallback_reason": None,
            "changed_paths": ["A.swift"],
            "unowned_paths": [],
            "unit_bundles": self.full["units"],
            "snapshot_bundles": self.full["snapshots"],
            "host_tests": [],
            "tla_specs": ["Launch"],
            "tla_reasons": {"Launch": ["Launch.tla"]},
            "independent_checks": ["architecture"],
        }
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name) / "ci-test-build"
        self.root.mkdir()
        self.env["TEST_WORKDIR"] = str(self.root)
        self.path = self.root / "selection.json"
        self.manifest = self.root / "manifest.json"
        self.record = {
            "commit": self.env["CI_HEAD_SHA"],
            "formatVersion": selection.test_artifacts.FORMAT_VERSION,
            "schemes": {selection.UNITS: "unit", selection.SNAPSHOTS: "snapshots"},
            "groupedSuiteOwners": {"Suite": "AppTests"},
        }
        selection.save(self.manifest, self.record)
        self.xml = self.root / "results.xml"
        for mock in (
            patch.object(selection, "BUILD", self.root),
            patch.object(
                selection,
                "git",
                side_effect=lambda *args: (
                    {"HEAD": "a" * 40, "HEAD^{tree}": "d" * 40}.get(args[-1], "c" * 40)
                    if args[0] == "rev-parse"
                    else "c" * 40
                ),
            ),
            patch.object(selection, "full_assignment", return_value=self.full),
            patch.object(
                selection.test_artifacts,
                "load_and_validate",
                side_effect=lambda root: json.loads(
                    (root / "manifest.json").read_text()
                ),
            ),
        ):
            mock.start()
            self.addCleanup(mock.stop)
        self.original_audit = selection.audit_ownership
        self.guard = self.start_patch(
            patch.object(selection, "audit_ownership", return_value=False)
        )
        self.preview = self.start_patch(
            patch.object(selection.subprocess, "check_output")
        )
        self.propose("AppTests", "OneSnapshotTests", tests_only=False)
        capture = redirect_stdout(io.StringIO())
        capture.__enter__()
        self.addCleanup(capture.__exit__, None, None, None)

    def start_patch(self, mock):
        self.addCleanup(mock.stop)
        return mock.start()

    def build(self):
        self.env["CI_OWNERSHIP_RESULT"] = handoff(
            self.env,
            self.env["CI_VALIDATION_SCOPE"],
            self.setup_result,
            "9cb81189-d501-4293-9d52-8e8452e586b1",
        )
        with redirect_stderr(io.StringIO()) as diagnostics:
            selection.prepare(self.env)
        self.builder_diagnostics = diagnostics.getvalue()
        selection.bind(self.env)
        return json.loads(self.path.read_text())

    def propose(self, *names, tests_only=True):
        catalog = json.loads(
            (selection.ROOT / "Tools/CI/ci-validation-jobs.json").read_text()
        )
        rows = list(_native(names, catalog["circleci"], review=False))
        self.report["explanation"].update(
            paths={"A.swift": {"chains": {name: ["App"] for name in names}}},
            proposed=deepcopy(rows),
            effective=rows,
        )
        self.report.update(
            selected=sorted(names),
            skipped=sorted(
                set(self.full["units"] + self.full["snapshots"]) - set(names)
            ),
            reasons={name: ["A.swift"] for name in names},
            tests_only=tests_only,
        )
        self.preview.return_value = json.dumps(self.report)


class SelectionTests(SelectionFixture):
    def test_manual_and_push_coverage_use_empty_pr_identity(self):
        for trigger in ("api", "push"):
            with self.subTest(trigger=trigger):
                env = dict(
                    self.env,
                    CI_EVENT=trigger,
                    CI_PR_NUMBER="<nil>",
                    CI_HEAD_SHA="<nil>",
                    CI_BASE_SHA="<nil>",
                    CI_VALIDATION_SCOPE="full",
                )
                env["CI_OWNERSHIP_RESULT"] = handoff(
                    env, "full", "checked", "9cb81189-d501-4293-9d52-8e8452e586b1"
                )
                event = selection.identity(env)
                self.assertEqual(
                    (event["pr"], event["base"], event["pr_head"]), ("", "", "")
                )
                self.assertEqual(event["head"], self.env["CI_CHECKOUT_SHA"])

    @patch.object(selection, "POLICY", "compare")
    def test_compare_previews_production_once_and_runs_all_suites(self):
        actual = self.build()
        self.preview.assert_called_once()
        self.assertEqual(
            self.preview.call_args.args[0],
            ["./test", "--dry-run", "--json", "--base", "b" * 40, "--head", "a" * 40],
        )
        self.assertEqual(
            actual["candidate"]["shards"],
            [["OneSnapshotTests/A"], ["OneSnapshotTests/Intake"]],
        )
        self.assertEqual(actual["assignment"], self.full)
        self.assertEqual(actual["report"], self.report)
        self.assertEqual(actual["requested"], "full")
        self.assertEqual(actual["manifest"], selection.digest(self.manifest))

    def test_only_production_policy_filters_eligible_scopes(self):
        for policy, tests_only, expected in (
            ("compare", True, "full"),
            ("unknown", True, "full"),
            (None, True, "full"),
            ("test-only", True, "full"),
            ("production", False, "affected"),
            ("production", True, "affected"),
        ):
            with (
                self.subTest(policy=policy, tests_only=tests_only),
                patch.object(selection, "POLICY", policy),
            ):
                self.propose("AppTests", "OneSnapshotTests", tests_only=tests_only)
                data = self.build()
                self.assertEqual(data["requested"], expected)
                self.assertEqual(
                    data["assignment"],
                    data["full" if expected == "full" else "candidate"],
                )

    @patch.object(selection, "POLICY", "production")
    def test_manual_missing_preview_and_unsafe_fallback_still_build_full(self):
        with patch.dict(self.env, CI_VALIDATION_SCOPE="full"):
            self.assertEqual(self.build()["assignment"], self.full)
        self.preview.return_value = "{}"
        self.assertEqual(self.build()["requested"], "full")
        self.propose(*self.full["units"], *self.full["snapshots"], tests_only=False)
        self.report.update(mode="full", fallback_reason="Unsafe Git mode")
        self.preview.return_value = json.dumps(self.report)
        self.assertEqual(self.build()["requested"], "full")

    @patch.object(selection, "POLICY", "production")
    @patch.object(selection.subprocess, "run")
    def test_filtered_units_use_logical_names_and_empty_snapshots_never_execute(
        self, run
    ):
        self.propose("AppTests")
        self.preview.side_effect = lambda command, **kw: (
            "no\n" if command[0] == "bash" else json.dumps(self.report)
        )
        self.record["schemes"].pop(selection.SNAPSHOTS)
        selection.save(self.manifest, self.record)
        self.build()
        selection.build(self.env)
        self.assertEqual(run.call_args.args[0][:2], ["./test", "--all"])
        selection.worker_command(self.env, "units", run=False)
        selection.worker_command(self.env, "units", run=True)
        self.assertEqual(
            run.call_args.args[0],
            [
                "./test",
                "AppTests",
                "--shared",
                "--os",
                "27.2",
                "--test-artifacts",
                str(self.root),
                "--skip-architecture",
            ],
        )
        run.reset_mock()
        self.env["CIRCLE_NODE_TOTAL"] = "2"
        selection.worker_command(self.env, "snapshots", run=False)
        result = json.loads(
            (self.root.parent / "ci-results/results/snapshots-0.json").read_text()
        )
        self.assertEqual(result["cases"], 0)
        self.assertEqual(result["omitted"], self.full["shards"][0])
        with self.assertRaisesRegex(ValueError, "assignment"):
            selection.worker_command(self.env, "snapshots", run=True)
        run.assert_not_called()

    @patch.object(selection, "POLICY", "production")
    def test_inventory_enumeration_keeps_snapshot_scheme_with_unit_only_work(self):
        self.propose("AppTests")
        self.preview.side_effect = lambda command, **kw: (
            "yes\n" if command[0] == "bash" else json.dumps(self.report)
        )
        value = self.build()
        self.assertEqual(value["schemes"], [selection.UNITS, selection.SNAPSHOTS])
        self.assertFalse(value["assignment"]["snapshots"])

    @patch.object(selection, "POLICY", "production")
    @patch.object(selection.subprocess, "run")
    def test_snapshots_only_intersect_intake_and_require_unchanged_assignment(
        self, run
    ):
        self.propose("OneSnapshotTests")
        self.record["schemes"].pop(selection.UNITS)
        self.record.pop("groupedSuiteOwners")
        selection.save(self.manifest, self.record)
        self.build()
        selection.build(self.env)
        self.assertEqual(run.call_args.args[0][:2], ["./test", "--snapshots"])
        selection.worker_command(self.env, "units", run=False)
        self.assertEqual((self.root / "assignment.txt").read_text(), "")
        self.env.update(CIRCLE_NODE_TOTAL="2", CIRCLE_NODE_INDEX="1")
        selection.worker_command(self.env, "snapshots", run=False)
        path = self.root / "assignment.txt"
        self.assertEqual(path.read_text(), "OneSnapshotTests/Intake\n")
        selection.worker_command(self.env, "snapshots", run=True)
        self.assertEqual(
            run.call_args.args[0][:4],
            ["./test", "--snapshots", "--only-file", str(path)],
        )
        path.write_text("TwoSnapshotTests/B\n")
        with self.assertRaisesRegex(ValueError, "assignment"):
            selection.worker_command(self.env, "snapshots", run=True)

    @patch.object(selection, "POLICY", "production")
    def test_invalid_build_map_and_tampered_policy_are_rejected(self):
        self.propose("AppTests", "OneSnapshotTests")
        data = self.build()
        self.assertEqual(data["requested"], "affected")
        for key, value in (
            ("schemes", [selection.SNAPSHOTS]),
            ("assignment", self.full),
            ("requested", "full"),
        ):
            with self.subTest(key=key), self.assertRaises(ValueError):
                selection.validate_event({**data, key: value}, self.env)
        for key, value in (
            ("groupedSuiteOwners", {}),
            ("groupedSuiteOwners", {"Suite": "FakeTests"}),
            ("schemes", {}),
            ("commit", "0" * 40),
        ):
            selection.save(self.manifest, {**self.record, key: value})
            with self.subTest(key=key, value=value), self.assertRaises(ValueError):
                self.build()
        with (
            patch.object(selection, "POLICY", "compare"),
            self.assertRaisesRegex(ValueError, "Stale"),
        ):
            selection.validate_event(data, self.env)

    @patch.object(selection, "POLICY", "production")
    def test_full_vs_executed_counts_remain_distinct_after_filtering(self):
        self.propose("AppTests", "OneSnapshotTests")
        self.build()
        self.xml.write_text(
            '<testsuites><testcase file="AppTests/A" id="a"/></testsuites>'
        )
        selection.compare(self.env, "units", self.xml)
        result = json.loads((self.root / "comparison.json").read_text())
        self.assertEqual(result["assigned"], ["AppTests"])
        self.assertEqual(result["omitted"], ["OtherTests"])
        self.assertFalse(result["missing"])

    def test_missing_preflight_or_force_cannot_be_overridden_by_a_valid_preview(self):
        for changes in (
            {"CI_VALIDATION_SCOPE": "full"},
            {"CI_EVENT": "api"},
            {"CI_EVENT": "push"},
            {"CI_BASE_SHA": "missing"},
            {"CI_PR_NUMBER": ""},
        ):
            with self.subTest(changes=changes), patch.dict(self.env, changes):
                value = self.build()
                self.assertIsNone(value["candidate"])
                self.assertEqual(value["assignment"], self.full)
                self.preview.assert_not_called()
        self.guard.side_effect = ValueError("shortcut overlaps")
        self.env["CI_VALIDATION_SCOPE"] = "full"
        with self.assertRaisesRegex(ValueError, "shortcut"):
            self.build()

    def test_missing_setup_handoff_or_invalid_platform_never_builds(self):
        with self.assertRaisesRegex(ValueError, "handoff"):
            selection.prepare(self.env)
        for changes in (
            {"CI_VALIDATION_SCOPE": ""},
            {"CIRCLECI": "false"},
            {"GITHUB_ACTIONS": "true"},
            {"CI_VALIDATED_XCODE": "26.1"},
            {"CI_VALIDATED_RUNTIME": "27.0"},
        ):
            with (
                self.subTest(changes=changes),
                patch.dict(self.env, changes),
                self.assertRaises(ValueError),
            ):
                self.build()
        self.preview.assert_not_called()
        diagnostic = json.loads(
            (self.root.parent / "ci-build-decision.json").read_text()
        )
        self.assertEqual(diagnostic["stage"], "inventory")
        self.assertFalse(self.path.exists())

    def test_missing_or_inconsistent_ownership_results_never_authorize_a_worker(self):
        data = self.build()
        tampered = deepcopy(data["report"])
        tampered["explanation"]["effective"].pop()
        for mutation in (
            {"report": tampered},
            {"violation": 0},
            {"violation": True},
            {"audit_violation": False},
            {"event": {**data["event"], "provider": "github"}},
            {"event": {**data["event"], "runtime": "27.1"}},
            {"event": {**data["event"], "setup": {}}},
        ):
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                selection.validate_event({**data, **mutation}, self.env)
        for key in ("violation", "audit_violation"):
            with self.subTest(key=key), self.assertRaises(KeyError):
                selection.validate_event(
                    {k: v for k, v in data.items() if k != key}, self.env
                )
        for key in (
            "CI_OWNERSHIP_RESULT",
            "CI_VALIDATED_XCODE",
            "CI_VALIDATED_RUNTIME",
        ):
            with (
                self.subTest(key=key),
                patch.dict(self.env, {key: ""}),
                self.assertRaises(ValueError),
            ):
                selection.worker_command(self.env, "units", run=True)

    def test_wrong_checkout_never_builds_and_history_failure_runs_full(self):
        with (
            patch.dict(self.env, CI_HEAD_SHA="9" * 40),
            self.assertRaisesRegex(ValueError, "Checkout"),
        ):
            self.build()
        self.preview.assert_not_called()
        self.preview.side_effect = subprocess.CalledProcessError(1, "git")
        self.assertIsNone(self.build()["candidate"])
        self.assertIn("Running full validation", self.builder_diagnostics)

    def test_corrupt_preview_does_not_reduce_the_assignment(self):
        for changes in (
            {"format_version": 1},
            {"format_version": 2.0},
            {"explanation": {}},
            {"explanation": {"version": 1, "violation": 0}},
            {"tests_only": "true"},
            {"tests_only": 1},
            {"comparison": {**self.report["comparison"], "merge_base": "0" * 40}},
            {
                "comparison": {
                    **self.report["comparison"],
                    "includes_local_changes": True,
                }
            },
            {"unit_bundles": ["AppTests"]},
            {"selected": ["--everything"]},
            {"skipped": []},
            {"reasons": {}},
            {"selected": ["AppTests", "AppTests"]},
            {"selected": []},
            {"unowned_paths": ["Unowned.swift"]},
            {"mode": "full", "fallback_reason": "unavailable"},
        ):
            with self.subTest(changes=changes):
                self.preview.return_value = json.dumps({**self.report, **changes})
                actual = self.build()
                self.assertIsNone(actual["candidate"])
                self.assertEqual(actual["assignment"], self.full)
                self.assertTrue(actual["fallback"])

    def test_absent_assignment_evidence_is_unavailable_without_a_proven_omission(self):
        del self.report["explanation"]["proposed"]
        self.preview.return_value = json.dumps(self.report)
        actual = self.build()
        self.assertFalse(actual["violation"])
        self.assertEqual(actual["requested"], "full")
        self.assertIsNone(actual["report"])

    def test_disagreeing_commands_cannot_authorize_native_filtering(self):
        self.report["explanation"]["proposed"][0]["command"] = "./test OtherTests"
        self.preview.return_value = json.dumps(self.report)
        actual = self.build()
        self.assertTrue(actual["violation"])
        self.assertEqual(actual["assignment"], self.full)
        self.assertIn("Conflicting proposed and effective", self.builder_diagnostics)

    def test_full_baseline_can_assign_more_than_the_graph_selected(self):
        self.propose(*self.full["units"], *self.full["snapshots"])
        all_rows = self.report["explanation"]["effective"]
        self.propose("AppTests")
        self.report["explanation"].update(
            baseline="full", proposed=all_rows, effective=all_rows
        )
        self.preview.return_value = json.dumps(self.report)
        actual = self.build()
        self.assertFalse(actual["violation"])
        self.assertEqual(actual["assignment"], self.full)
        self.assertEqual(actual["candidate"]["units"], ["AppTests"])

    def test_empty_independent_proposal_can_keep_the_full_native_floor(self):
        self.propose(*self.full["units"], *self.full["snapshots"])
        all_rows = self.report["explanation"]["effective"]
        self.propose()
        self.report["mode"] = "empty"
        self.report["explanation"].update(
            baseline="native", proposed=all_rows, effective=all_rows
        )
        self.assertFalse(selection.preview_violation(self.report))
        self.preview.return_value = json.dumps(self.report)
        actual = self.build()
        self.assertFalse(actual["violation"])
        self.assertEqual(actual["assignment"], self.full)

    def test_empty_selection_still_checks_known_native_consumers(self):
        self.propose()
        info = self.report["explanation"]
        info["paths"]["A.swift"]["chains"]["OneSnapshotTests"] = ["App"]
        for mode in ("empty", "affected"):
            with self.subTest(mode=mode):
                self.preview.return_value = json.dumps({**self.report, "mode": mode})
                actual = self.build()
                self.assertTrue(actual["violation"])
                self.assertIn(
                    "Missing selection for OneSnapshotTests", self.builder_diagnostics
                )
                self.assertEqual(actual["assignment"], self.full)

    def test_a_proven_omission_survives_other_unreadable_evidence(self):
        for bad, missing in (("effective", "proposed"), ("proposed", "effective")):
            with self.subTest(unreadable=bad):
                report = deepcopy(self.report)
                report["explanation"][missing].pop()
                report["explanation"][bad] = [None]
                self.preview.return_value = json.dumps(report)
                self.assertTrue(self.build()["violation"])

    def test_consistent_partition_cannot_hide_a_proven_consumer(self):
        for key, value in (
            ("chains", {"OtherTests": ["App"]}),
            ("declarations", {".ciconfig": ["OtherTests"]}),
        ):
            with self.subTest(source=key):
                report = deepcopy(self.report)
                report["explanation"]["paths"]["A.swift"][key] = value
                self.preview.return_value = json.dumps(report)
                actual = self.build()
                self.assertTrue(actual["violation"])
                self.assertEqual(actual["assignment"], self.full)

    def test_ambiguous_preview_runs_full_but_ambiguous_handoff_fails(self):
        self.preview.return_value = '{"mode":"full",' + json.dumps(self.report)[1:]
        data = self.build()
        self.assertIsNone(data["candidate"])
        self.assertEqual(data["assignment"], self.full)
        for edit in ({"version": 2.0}, {"unknown": "value"}):
            with self.subTest(edit=edit), self.assertRaisesRegex(ValueError, "Stale"):
                selection.validate_event(
                    {**data, "event": {**data["event"], **edit}}, self.env
                )
        self.path.write_text('{"requested":"affected",' + self.path.read_text()[1:])
        with self.assertRaisesRegex(ValueError, "Duplicate field"):
            selection.load_selection(self.env)

    def test_wrong_pipeline_worker_or_changed_manifest_cannot_supply_results(self):
        value = self.build()
        for key in (
            "CI_PIPELINE_ID",
            "CIRCLE_WORKFLOW_ID",
            "CI_BASE_SHA",
            "CI_PR_NUMBER",
        ):
            with (
                self.subTest(key=key),
                patch.dict(self.env, {key: "stale"}),
                self.assertRaisesRegex(ValueError, "Stale"),
            ):
                selection.compare(self.env, "units", self.xml)
        bad = deepcopy(value)
        bad["assignment"]["shards"][0] = []
        with self.assertRaisesRegex(ValueError, "assignment"):
            selection.validate_event(bad, self.env)
        self.manifest.write_text("replaced")
        with self.assertRaisesRegex(ValueError, "different build"):
            selection.compare(self.env, "units", self.xml)

    @patch.object(selection, "POLICY", "compare")
    def test_failed_omission_is_published_before_failure_and_holes_fail(self):
        self.build()
        with self.assertRaises(FileNotFoundError):
            selection.compare(self.env, "units", self.xml)
        for kind, extra in (
            ("omitted_failures", "<failure/>"),
            ("skipped_only", "<skipped/>"),
            ("duplicate", ""),
            ("unexpected", ""),
            ("missing", ""),
        ):
            with self.subTest(kind=kind):
                first = '<testcase file="AppTests/A" id="AppTests/A/test()"/>'
                last = f'<testcase file="OtherTests/B" id="OtherTests/B/test()">{extra}</testcase>'
                extra_case = {
                    "duplicate": first,
                    "unexpected": '<testcase file="Elsewhere/C" id="Other"/>',
                }.get(kind, "")
                self.xml.write_text(
                    "<testsuites>"
                    + first
                    + ("" if kind == "missing" else last)
                    + extra_case
                    + "</testsuites>"
                )
                with self.assertRaisesRegex(ValueError, "coverage"):
                    selection.compare(self.env, "units", self.xml)
                result = json.loads((self.root / "comparison.json").read_text())
                self.assertTrue(result[kind])
                self.assertEqual(result["omitted"], ["OtherTests"])

    def test_empty_intake_requires_a_matching_builder_and_explicit_report(self):
        self.build()
        self.env.update(CIRCLE_NODE_INDEX="1", CIRCLE_NODE_TOTAL="2")
        with self.assertRaisesRegex(ValueError, "nonempty assignment"):
            selection.compare(self.env, "snapshots", None)
        self.full["shards"][1] = []
        self.build()
        selection.compare(self.env, "snapshots", None)
        result = json.loads((self.root / "comparison.json").read_text())
        self.assertEqual(result["actual"], [])
        self.assertEqual(result["cases"], 0)
        self.assertEqual(result["index"], 1)

    def test_snapshot_assignment_covers_intake_and_validates_actual_suite_names(self):
        self.build()
        self.env.update(CIRCLE_NODE_INDEX="1", CIRCLE_NODE_TOTAL="2")
        self.xml.write_text(
            '<testsuites><testcase file="OneSnapshotTests/Intake" id="case"/></testsuites>'
        )
        selection.compare(self.env, "snapshots", self.xml)
        result = json.loads((self.root / "comparison.json").read_text())
        self.assertEqual(result["actual"], ["OneSnapshotTests/Intake"])
        self.env["CIRCLE_NODE_INDEX"] = "0"
        with self.assertRaisesRegex(ValueError, "coverage"):
            selection.compare(self.env, "snapshots", self.xml)
