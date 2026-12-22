"""Exercise the offline comparison on one synthetic full run."""

import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import compare_selection as compare
import selection
from verify_coverage import assignments
from Tools.CI.Tests import test_ci_actions_evidence


class ComparisonTests(unittest.TestCase):
    def setUp(self):
        # This fixture assigned every bundle despite a narrower proposal.
        policy = patch.object(selection, "POLICY", "compare")
        policy.start()
        self.addCleanup(policy.stop)
        # Use the actual workflow fixture, including required and skipped steps.
        actions = test_ci_actions_evidence.ActionsEvidenceTests()
        actions.setUp()
        self.run = actions.run
        self.jobs = {
            "jobs": list(actions.jobs.values()),
            "total_count": len(actions.jobs),
        }
        self.host = actions.jobs["Build & Test (macOS)"]
        self.event = {
            "pr": "42",
            "head": actions.head,
            "pr_head": actions.head,
            "base": actions.base,
            "tree": "d" * 40,
            "merge_base": "e" * 40,
            "repository": "owner/repo",
            "event": "pull_request",
            "version": selection.VERSION,
            "scope": "candidate",
            "policy": selection.POLICY,
            "pipeline": "pipeline",
            "workflow": "workflow",
        }
        full = {"units": ["A", "B"], "shards": [["Snapshot/A"], ["Snapshot/Intake"]]}
        proposal = {"units": ["A"], "shards": [[], []]}
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name) / "selection.json"
        selection.save(
            self.path,
            {
                "event": self.event,
                "builder": "build",
                "manifest": "a" * 64,
                "url": "build-url",
                "report": {"tla_specs": [], "mode": "affected", "tests_only": False},
                "candidate": proposal,
                "assignment": full,
                "full": full,
                "requested": "full",
                "violation": False,
            },
        )
        for mock in (
            patch.object(compare, "classify_diff", return_value=actions.decision),
            patch.object(selection, "full_assignment", return_value=full),
            patch.object(selection, "candidate", return_value=proposal),
            patch.object(
                selection,
                "git",
                side_effect=[
                    actions.head,
                    self.event["tree"],
                    self.event["merge_base"],
                    actions.tree,
                ],
            ),
        ):
            mock.start()
            self.addCleanup(mock.stop)
        self.workers = []
        for (name, index), assigned in assignments(full).items():
            selected = assignments(proposal)[name, index]
            self.workers.append(
                {
                    "event": self.event,
                    "worker": name,
                    "index": index,
                    "builder": "build",
                    "selection": selection.digest(self.path),
                    "url": "worker-url",
                    "job": name,
                    "assigned": assigned,
                    "actual": assigned,
                    "cases": 3,
                    "candidate": selected,
                    "omitted": sorted(set(assigned) - set(selected)),
                    "missing": [],
                    "unexpected": [],
                    "duplicate": [],
                    "skipped_only": [],
                    "failed": [],
                    "omitted_failures": [],
                }
            )

    def summary(self):
        return compare.summarize(self.path, self.run, self.jobs, self.workers)

    def test_complete_attempt_and_full_assignment(self):
        result = self.summary()
        self.assertFalse(result["failures"])
        self.assertEqual(
            result["coverage"]["units-0"],
            {
                "full": 2,
                "candidate": 1,
                "actual": 2,
                "omitted": 1,
                "cases": 3,
                "url": "worker-url",
            },
        )
        self.assertEqual(result["coverage"]["snapshots-1"]["omitted"], 1)

    def test_saved_v1_comparison_has_no_separate_full_inventory(self):
        builder = json.loads(self.path.read_text())
        builder.pop("full")
        self.event["version"] = 1
        self.event["policy"] = "compare"
        builder["event"] = self.event
        selection.save(self.path, builder)
        for worker in self.workers:
            worker["selection"] = selection.digest(self.path)
        self.assertFalse(self.summary()["failures"])

    def apply_policy(self, policy, *, tests_only=False):
        builder = selection.read_record(self.path)
        self.event["policy"] = policy
        builder["event"] = self.event
        builder["report"]["tests_only"] = tests_only
        selection.save(self.path, builder)
        for worker in self.workers:
            worker["selection"] = selection.digest(self.path)

    @patch.object(selection, "POLICY", "test-only")
    def test_production_keeps_full_comparisons_during_test_only_rollout(self):
        self.apply_policy("test-only")
        self.assertFalse(self.summary()["failures"])

    @patch.object(selection, "POLICY", "test-only")
    def test_filtered_run_cannot_masquerade_as_full(self):
        self.apply_policy("test-only", tests_only=True)
        with self.assertRaisesRegex(ValueError, "full comparison"):
            self.summary()

    @patch.object(selection, "POLICY", "production")
    def test_filtered_production_change_cannot_supply_a_full_comparison(self):
        self.apply_policy("production")
        with self.assertRaisesRegex(ValueError, "full comparison"):
            self.summary()

    @patch.object(selection, "POLICY", "test-only")
    def test_current_record_must_match_checked_out_policy(self):
        self.apply_policy("compare")
        with self.assertRaisesRegex(ValueError, "full comparison"):
            self.summary()

    def test_current_comparison_requires_the_full_inventory(self):
        builder = json.loads(self.path.read_text())
        builder.pop("full")
        selection.save(self.path, builder)
        with self.assertRaisesRegex(ValueError, "Expected a full comparison"):
            self.summary()

    def test_failed_host_step_and_omitted_case_are_both_visible(self):
        self.host["conclusion"] = "failure"
        step = next(
            s for s in self.host["steps"] if s["name"] == "Host-side regression tests"
        )
        step["conclusion"] = "failure"
        self.workers[0].update(failed=["B/test"], omitted_failures=["B/test"])
        failures = self.summary()["failures"]
        self.assertEqual(failures["github"][self.host["name"]], [step["name"]])
        self.assertEqual(failures["units-0"]["omitted_failures"], ["B/test"])

    def test_missing_intake_report_and_late_github_attempt(self):
        self.workers.pop()
        self.host["run_attempt"] -= 1
        failures = self.summary()["failures"]
        self.assertEqual(failures["missing_reports"], [("snapshots", 1)])
        self.assertIn("github", failures)

    def test_wrong_github_base(self):
        marker = next(
            s
            for j in self.jobs["jobs"]
            for s in j["steps"]
            if s["name"].startswith("PR base ")
        )
        marker["name"] = "PR base " + "1" * 40
        self.assertIn("github", self.summary()["failures"])

    def test_updated_merge_parent_still_requires_the_same_decision_and_marker(self):
        base = "6" * 40
        checkout = "9" * 40
        tree = "b" * 40
        head = self.event["head"]
        selection.git.side_effect = [
            head,
            self.event["tree"],
            self.event["merge_base"],
            f"{base} {head}",
            self.event["base"],
            self.event["merge_base"],
            tree,
            tree,
        ]
        result = compare.summarize(
            self.path, self.run, self.jobs, self.workers, checkout
        )
        self.assertFalse(result["failures"])
        self.assertEqual(result["github_checkout"], checkout)
        compare.classify_diff.assert_called_with(
            selection.ROOT, base, head, pull_request=True, checkout=checkout
        )
        selection.git.assert_any_call(
            "merge-tree", "--write-tree", "--no-messages", base, head
        )

    def test_reject_wrong_head_divergent_base_changed_diff_or_tampered_tree(self):
        parents = f"{'6' * 40} {self.event['head']}"
        base, common = self.event["base"], self.event["merge_base"]
        decision = compare.classify_diff.return_value
        for evidence, expected in (
            (["wrong head"], decision),
            ([parents, "older"], decision),
            ([parents, base, "changed"], decision),
            ([parents, base, common], None),
            ([parents, base, common, "real", "different"], decision),
        ):
            with self.subTest(evidence=evidence), self.assertRaises(ValueError):
                selection.git.side_effect = evidence
                compare.merge_tree(self.event, expected, "9" * 40)

    def test_different_prospective_merge_tree(self):
        marker = next(
            s
            for j in self.jobs["jobs"]
            for s in j["steps"]
            if s["name"].startswith("Check agent guidance for PR ")
        )
        marker["name"] = "Check agent guidance for PR #42 on tree " + "0" * 40
        self.assertIn("github", self.summary()["failures"])

    def test_report_from_another_build(self):
        self.workers[0]["selection"] = "different"
        with self.assertRaisesRegex(ValueError, "Stale"):
            self.summary()

    def test_malformed_failure_record(self):
        self.workers[0]["omitted_failures"] = None
        self.assertIn("units-0", self.summary()["failures"])

    def test_duplicate_snapshot_worker(self):
        self.workers.append(self.workers[-1])
        with self.assertRaisesRegex(ValueError, "duplicate"):
            self.summary()
