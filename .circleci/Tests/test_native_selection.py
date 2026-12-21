"""Exercise the builder handoff and actual JUnit comparison without SwiftPM."""

from contextlib import redirect_stdout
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


class SelectionTests(unittest.TestCase):
    def setUp(self):
        self.env = {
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
            "comparison": {
                "head_commit": "a" * 40,
                "base_commit": "b" * 40,
                "merge_base": "c" * 40,
                "includes_local_changes": False,
            },
            "mode": "affected",
            "fallback_reason": None,
            "tests_only": True,
            "changed_paths": ["A.swift"],
            "unowned_paths": [],
            "unit_bundles": self.full["units"],
            "snapshot_bundles": self.full["snapshots"],
            "selected": ["AppTests", "OneSnapshotTests"],
            "skipped": ["OtherTests", "TwoSnapshotTests"],
            "host_tests": [],
            "tla_specs": ["Launch"],
            "tla_reasons": {"Launch": ["Launch.tla"]},
            "independent_checks": ["architecture"],
            "reasons": {"AppTests": ["A.swift"], "OneSnapshotTests": ["A.swift"]},
        }
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.env["TEST_WORKDIR"] = temp.name
        self.path = self.root / "selection.json"
        self.manifest = self.root / "manifest.json"
        self.manifest.write_text("{}")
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
                return_value={
                    "schemes": ["Stuff-iOS-FullTests", "StuffSnapshotTests"],
                    "groupedSuiteOwners": {"Suite": "AppTests"},
                },
            ),
        ):
            mock.start()
            self.addCleanup(mock.stop)
        self.guard = self.start_patch(patch.object(selection, "validate_shortcuts"))
        self.preview = self.start_patch(
            patch.object(
                selection.subprocess,
                "check_output",
                return_value=json.dumps(self.report),
            )
        )
        capture = redirect_stdout(io.StringIO())
        capture.__enter__()
        self.addCleanup(capture.__exit__, None, None, None)

    def start_patch(self, mock):
        self.addCleanup(mock.stop)
        return mock.start()

    def build(self):
        selection.prepare(self.env)
        selection.bind(self.env)
        return json.loads(self.path.read_text())

    def test_pinned_preview_runs_once_and_all_suites_still_run(self):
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

    def test_missing_preflight_or_force_cannot_be_overridden_by_a_valid_preview(self):
        for changes in (
            {"CI_VALIDATION_SCOPE": "full"},
            {"CI_VALIDATION_SCOPE": ""},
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

    def test_wrong_checkout_never_builds_and_history_failure_runs_full(self):
        with (
            patch.dict(self.env, CI_HEAD_SHA="9" * 40),
            self.assertRaisesRegex(ValueError, "Checkout"),
        ):
            self.build()
        self.preview.assert_not_called()
        self.preview.side_effect = subprocess.CalledProcessError(1, "git")
        self.assertIsNone(self.build()["candidate"])

    def test_corrupt_preview_does_not_reduce_the_assignment(self):
        for changes in (
            {"format_version": 1},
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
