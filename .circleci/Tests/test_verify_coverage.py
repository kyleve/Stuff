"""Exercise the Linux verifier against manifests and reports from native workers."""

from contextlib import redirect_stderr, redirect_stdout
import io
import json
import os
import subprocess
from unittest.mock import patch
from uuid import uuid4

from test_native_selection import SelectionFixture
import selection
import verify_coverage


class VerificationTests(SelectionFixture):
    def setUp(self):
        super().setUp()
        self.env.update(
            CI_PIPELINE_ID=str(uuid4()),
            CIRCLE_WORKFLOW_ID=str(uuid4()),
            CIRCLE_WORKFLOW_JOB_ID=str(uuid4()),
        )
        self.results = self.root / "results"
        self.units = self.results / "units-0.json"
        self.intake = self.results / "snapshots-1.json"
        self.summary = self.root / "coverage.json"

    def attach(self):
        builder = self.build()
        assignment = builder["assignment"]
        jobs = {"units": str(uuid4()), "snapshots": str(uuid4())}
        for worker, shards in (
            ("units", [assignment["units"]]),
            ("snapshots", assignment["shards"]),
        ):
            for index, names in enumerate(shards):
                env = dict(
                    self.env,
                    CIRCLE_WORKFLOW_JOB_ID=jobs[worker],
                    CIRCLE_NODE_TOTAL=str(len(shards)),
                    CIRCLE_NODE_INDEX=str(index),
                )
                cases = "".join(
                    f'<testcase id="{case}" file="{name}"/>'
                    for case, name in enumerate(names)
                )
                self.xml.write_text(f"<testsuites>{cases}</testsuites>")
                selection.compare(env, worker, self.xml if names else None)
        (self.root.parent / "ci-results" / "results").rename(self.results)
        self.env["CIRCLE_WORKFLOW_JOB_ID"] = str(uuid4())
        # A Linux reader must never probe Xcode or recompute Swift dependencies.
        selection.test_artifacts.load_and_validate.side_effect = AssertionError
        self.preview.side_effect = AssertionError
        return builder

    @patch.object(selection, "POLICY", "production")
    def test_shard_rebalance_requires_every_snapshot_and_an_empty_unit_report(self):
        self.propose(*self.full["snapshots"], tests_only=False)
        self.record["schemes"].pop(selection.UNITS)
        self.record.pop("groupedSuiteOwners")
        selection.save(self.manifest, self.record)
        self.attach()
        proof = verify_coverage.verify(self.env)
        self.assertEqual(proof["requested"], "affected")
        self.assertEqual(proof["snapshots"], self.full["snapshots"])
        self.assertEqual(proof["units"], [])
        self.assertEqual(proof["coverage"]["units-0"]["cases"], 0)
        self.units.unlink()
        with self.assertRaisesRegex(ValueError, "Missing"):
            verify_coverage.verify(self.env)

    def test_full_fallback_without_preview_publishes_positive_evidence(self):
        self.env["CI_VALIDATION_SCOPE"] = "full"
        self.setup_result = "unavailable"
        self.attach()
        output = io.StringIO()
        with patch.dict(os.environ, self.env), redirect_stdout(output):
            self.assertEqual(verify_coverage.main(), 0)
        self.assertIn("Verified full native coverage", output.getvalue())
        proof = json.loads(self.summary.read_text())
        self.assertEqual(proof["selection"], selection.digest(self.path))
        self.assertEqual(proof["units"], self.full["units"])
        self.assertEqual(proof["snapshots"], self.full["snapshots"])
        self.assertEqual(proof["coverage"]["units-0"]["actual"], 2)
        self.assertIsNone(proof["coverage"]["units-0"]["omitted"])
        self.assertEqual(proof["coverage"]["snapshots-1"]["cases"], 1)
        self.assertEqual(
            proof["inventory"], {"units": 2, "snapshots": 2, "snapshot_suites": 3}
        )
        self.assertEqual(proof["snapshot_suites"], sorted(sum(self.full["shards"], [])))
        self.assertEqual(proof["event"]["setup"]["result"], "unavailable")
        self.assertFalse(proof["violation"])

    def assert_blocked_after_full_coverage(self):
        builder = self.attach()
        self.assertTrue(builder["violation"])
        self.assertEqual(builder["assignment"], self.full)
        self.assertEqual(builder["requested"], "full")
        self.summary.write_text("previous success")
        error = io.StringIO()
        with patch.dict(os.environ, self.env), redirect_stderr(error):
            self.assertEqual(verify_coverage.main(), 1)
        self.assertIn(
            "Ownership violation despite complete full coverage", error.getvalue()
        )
        self.assertFalse(self.summary.exists())
        self.intake.unlink()
        with self.assertRaisesRegex(ValueError, "Missing worker"):
            verify_coverage.verify(self.env)

    def test_setup_only_violation_blocks_after_full_execution(self):
        self.env["CI_VALIDATION_SCOPE"] = "full"
        self.setup_result = "violation"
        self.assert_blocked_after_full_coverage()
        self.preview.assert_not_called()
        self.guard.assert_called_once()

    def test_missing_proposal_with_known_mac_violation_still_blocks(self):
        self.report["explanation"].update(violation=True, reason="invalid_policy")
        self.report["selected"] = []
        self.preview.side_effect = subprocess.CalledProcessError(
            1, "test", output=json.dumps(self.report)
        )
        self.assert_blocked_after_full_coverage()

    def test_successful_preview_dropping_a_proposed_snapshot_still_blocks(self):
        self.report["explanation"]["proposed"].pop()
        self.preview.return_value = json.dumps(self.report)
        self.assert_blocked_after_full_coverage()

    def test_successful_preview_dropping_an_effective_unit_still_blocks(self):
        self.report["explanation"]["effective"].pop(0)
        self.preview.return_value = json.dumps(self.report)
        self.assert_blocked_after_full_coverage()

    def test_empty_selection_and_missing_proposal_cannot_hide_a_declared_consumer(self):
        self.propose()
        info = self.report["explanation"]
        info["paths"]["A.swift"]["declarations"] = {".ciconfig": ["OneSnapshotTests"]}
        del info["proposed"]
        self.preview.return_value = json.dumps(self.report)
        self.assert_blocked_after_full_coverage()

    def test_manual_control_audits_without_an_extra_preview(self):
        self.setup_result = "control"
        self.env.update(
            CI_EVENT="api", CI_MANUAL_FULL_GATE="true", CI_VALIDATION_SCOPE="full"
        )
        with patch.object(selection, "audit_ownership", self.original_audit):
            self.preview.side_effect = subprocess.CalledProcessError(
                1,
                "test",
                output=json.dumps(
                    {"format_version": 1, "violation": True, "errors": ["shortcut"]}
                ),
            )
            self.assert_blocked_after_full_coverage()
        self.assertIn("shortcut", self.builder_diagnostics)
        self.assertEqual(
            self.preview.call_args.args[0], ["./test", "--audit-ownership", "--json"]
        )
        self.assertTrue((self.root / "ownership-audit.json").exists())

    @patch.object(selection, "POLICY", "production")
    def test_filtered_coverage_includes_explicit_empty_intake(self):
        self.propose("AppTests", "TwoSnapshotTests")
        self.attach()
        proof = verify_coverage.verify(self.env)
        self.assertEqual(proof["requested"], "affected")
        self.assertEqual(proof["units"], ["AppTests"])
        self.assertEqual(proof["snapshots"], ["TwoSnapshotTests"])
        for label in ("units-0", "snapshots-0", "snapshots-1"):
            self.assertEqual(proof["coverage"][label]["omitted"], 1)
        self.assertEqual(proof["coverage"]["snapshots-1"]["cases"], 0)
        self.reject_reports(self.intake, {"cases": 1}, {"omitted": []})
        self.intake.unlink()
        with self.assertRaisesRegex(ValueError, "Missing"):
            verify_coverage.verify(self.env)

    @patch.object(selection, "POLICY", "production")
    def test_production_coverage_requires_selected_consumers_and_matching_policy(self):
        self.propose("AppTests", "OneSnapshotTests", tests_only=False)
        self.attach()
        proof = verify_coverage.verify(self.env)
        self.assertEqual(proof["requested"], "affected")
        self.assertEqual(proof["units"], ["AppTests"])
        self.assertEqual(proof["snapshots"], ["OneSnapshotTests"])
        self.assertEqual(proof["coverage"]["snapshots-1"]["actual"], 1)
        self.reject_reports(self.intake, {"actual": []})
        self.reject_reports(self.units, {"actual": self.full["units"]})
        for policy in ("test-only", "compare"):
            with (
                self.subTest(policy=policy),
                patch.object(selection, "POLICY", policy),
                self.assertRaisesRegex(ValueError, "Stale builder"),
            ):
                verify_coverage.verify(self.env)

    def reject_reports(self, path, *edits):
        report = json.loads(path.read_text())
        for edit in edits:
            with self.subTest(edit=edit), self.assertRaises(ValueError):
                selection.save(path, {**report, **edit})
                verify_coverage.verify(self.env)
        selection.save(path, report)

    def test_reject_stale_mixed_or_misplaced_workers(self):
        builder = self.attach()
        report = json.loads(self.units.read_text())
        self.reject_reports(
            self.intake,
            {"index": 0},
            {"job": str(uuid4())},
            {"selection": "1" * 64},
            {"builder": str(uuid4())},
            {"event": {**builder["event"], "workflow": str(uuid4())}},
        )
        self.reject_reports(
            self.units,
            {"job": builder["builder"]},
            {"job": self.env["CIRCLE_WORKFLOW_JOB_ID"]},
            {"job": json.loads(self.intake.read_text())["job"]},
            {"job": "invalid"},
            {"event": {**report["event"], "pipeline": str(uuid4())}},
        )

    @patch.object(selection, "POLICY", "compare")
    def test_reject_malformed_or_incomplete_reports(self):
        self.attach()
        self.reject_reports(
            self.units,
            {"cases": 0},
            {"cases": 1},
            {"cases": True},
            {"cases": 2.0},
            {"index": False},
            {"assigned": ["AppTests"]},
            {"actual": ["AppTests", "AppTests"]},
            {"candidate": []},
            {"omitted": []},
            {"unexpected_field": True},
            *({key: ["AppTests"]} for key in verify_coverage.ISSUES),
        )
        self.units.write_text('{"cases": 2,' + self.units.read_text()[1:])
        with self.assertRaisesRegex(ValueError, "Duplicate field"):
            verify_coverage.verify(self.env)

    def test_reject_extra_and_lost_reports_without_a_success_marker(self):
        self.attach()
        self.summary.write_text("previous result")
        self.units.rename(self.results / "units-old.json")
        with patch.dict(os.environ, self.env), redirect_stderr(io.StringIO()):
            self.assertEqual(verify_coverage.main(), 1)
            self.assertFalse(self.summary.exists())
            self.units.write_text((self.results / "units-old.json").read_text())
            self.assertEqual(verify_coverage.main(), 1)
            self.assertFalse(self.summary.exists())

    def test_reject_stale_manifest_pipeline_or_legacy_builder(self):
        builder = self.attach()
        with (
            patch.dict(self.env, CI_PIPELINE_ID=str(uuid4())),
            self.assertRaises(ValueError),
        ):
            verify_coverage.verify(self.env)
        selection.save(self.manifest, {**self.record, "changed": True})
        with self.assertRaisesRegex(ValueError, "different build"):
            verify_coverage.verify(self.env)
        selection.save(self.manifest, self.record)
        builder["event"]["version"] = 1
        selection.save(self.path, builder)
        with self.assertRaisesRegex(ValueError, "Stale builder"):
            verify_coverage.verify(self.env)

    def test_reject_overlapping_assignments(self):
        self.full["shards"][0].extend(self.full["shards"][1])
        self.attach()
        with self.assertRaisesRegex(ValueError, "Overlapping"):
            verify_coverage.verify(self.env)
