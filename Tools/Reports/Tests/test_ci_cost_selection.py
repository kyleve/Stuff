"""Verify selection attribution against CircleCI job and artifact identities."""

import subprocess
import unittest
from unittest.mock import patch

from Tools.Reports.Sources import ci_cost_selection


NATIVE = ["Build iOS Tests", "Build & Test (iOS)", "Snapshot Tests (iOS)"]
VERIFIER = "Verify iOS coverage"


def workflow(*names):
    jobs = [
        {
            "name": name,
            "id": f"00000000-0000-4000-8000-{i:012d}",
            "outcome": "succeeded",
        }
        for i, name in enumerate(names)
    ]
    return {
        "id": "workflow",
        "name": "iOS CI",
        "outcome": "succeeded",
        "jobs": {"items": jobs, "total_count": len(jobs), "is_truncated": False},
    }


class SelectionTests(unittest.TestCase):
    def setUp(self):
        self.trigger = {
            "type": "pull_request",
            "vcs": {
                "revision": "a" * 40,
                "target_repository_url": "https://github.com/kyleve/Stuff",
                "pull_requests": [{"number": 806}],
            },
        }
        self.run = {
            "id": "pipeline",
            "references": {"event": {"attributes": self.trigger}},
        }
        self.workflow = workflow(*NATIVE, VERIFIER)
        self.jobs = self.workflow["jobs"]["items"]
        self.event = {
            "version": 2,
            "pipeline": "pipeline",
            "workflow": "workflow",
            "event": "pull_request",
            "head": "a" * 40,
            "pr_head": "a" * 40,
            "pr": "806",
            "repository": "kyleve/Stuff",
            "scope": "candidate",
        }
        self.record = {
            "event": self.event,
            "requested": "full",
            "jobs": dict(
                zip(
                    ("builder", "units", "snapshots", "verifier"),
                    (j["id"] for j in self.jobs),
                )
            ),
        }
        self.fetch = patch.object(
            ci_cost_selection, "circle_records", side_effect=self.download
        )
        self.command = self.fetch.start()
        self.addCleanup(self.fetch.stop)

    def download(self, job, names):
        self.assertEqual(job, self.jobs[3]["id"])
        self.assertEqual(names, ("coverage.json",))
        return {"coverage.json": self.record}

    def select(self, workflow=None):
        return ci_cost_selection.selection(
            self.run,
            workflow or self.workflow,
            "efad8bf3-865d-47b9-8484-32bf3b39314a",
            "c" * 40,
        )

    def test_historical_and_focused_job_sets(self):
        for names, expected in [
            (NATIVE, "Full"),
            (NATIVE + ["Build Where Audiences"], "Full"),
            (["Documentation only"], "Skipped"),
            (["Validation skipped"], "Skipped"),
            (["Mr Review (iOS)"], "Mr Review"),
            (["Validation skipped", "Mr Review (iOS)"], "Unknown"),
            (NATIVE[:2], "Unknown"),
            (NATIVE + NATIVE, "Unknown"),
        ]:
            with self.subTest(names=names):
                self.assertEqual(self.select(workflow(*names)).mode, expected)
        self.command.assert_not_called()

    def test_verified_request_takes_precedence_over_preview(self):
        self.assertEqual(self.select().mode, "Full")
        self.record["requested"] = "affected"
        self.assertEqual(self.select().mode, "Affected")
        with patch.dict(self.event, scope="full"):
            self.assertEqual(self.select().mode, "Unknown")
        self.record["requested"] = "candidate"
        self.assertEqual(self.select().mode, "Unknown")

    def test_ownership_version_checks_policy_result_and_actual_inventory(self):
        self.event.update(
            version=3,
            policy="production",
            base="c" * 40,
            tree="d" * 40,
            provider="circleci",
            xcode="27.2",
            runtime="27.2",
            setup={"job": "efad8bf3-865d-47b9-8484-32bf3b39314a", "result": "checked"},
        )
        self.record.update(
            selection="b" * 64,
            violation=False,
            audit_violation=False,
            coverage={
                "units-0": dict(full=1, actual=1, cases=8),
                "snapshots-0": dict(full=1, actual=1, cases=3),
            },
            units=["CoreTests"],
            snapshots=["UISnapshotTests"],
            snapshot_suites=["UISnapshotTests/Home"],
            inventory={"units": 1, "snapshots": 1, "snapshot_suites": 1},
        )
        self.assertEqual(self.select().mode, "Full")
        for changes in (
            {"violation": True},
            {"event": {**self.event, "base": "1" * 40}},
            {
                "event": {
                    **self.event,
                    "setup": {
                        **self.event["setup"],
                        "job": "00000000-0000-4000-8000-000000000721",
                    },
                }
            },
            {"audit_violation": None},
            {"event": {**self.event, "provider": "github"}},
            {
                "event": {
                    **self.event,
                    "setup": {**self.event["setup"], "result": "violation"},
                }
            },
            {"snapshot_suites": []},
            {"inventory": {}},
        ):
            with self.subTest(changes=changes), patch.dict(self.record, changes):
                self.assertEqual(self.select().mode, "Unknown")
        self.record.update(requested="affected", audit_violation=None, units=[])
        self.record["coverage"]["units-0"].update(actual=0, cases=0)
        self.assertEqual(self.select().mode, "Affected")

    def test_manual_control_requires_verified_full_at_same_head(self):
        self.trigger["type"] = "api"
        self.event.update(event="api", scope="full", pr_head="", pr="", repository="/")
        self.assertEqual(self.select(workflow(*NATIVE)).mode, "Unknown")
        self.assertEqual(self.select().mode, "Full")
        self.record["requested"] = "affected"
        self.assertEqual(self.select().mode, "Unknown")

    def test_incomplete_or_failed_job_set_cannot_establish_selection(self):
        self.workflow["jobs"]["is_truncated"] = True
        self.assertEqual(self.select().mode, "Unknown")
        self.workflow["jobs"]["is_truncated"] = False
        self.jobs[1]["outcome"] = "failed"
        self.assertEqual(self.select().mode, "Unknown")
        self.command.assert_not_called()

    def test_stale_or_missing_artifact_is_unknown_but_transport_failure_propagates(
        self,
    ):
        for field in (
            "head",
            "workflow",
            "pipeline",
            "pr",
            "pr_head",
            "event",
            "repository",
        ):
            with self.subTest(field=field), patch.dict(self.event, {field: "stale"}):
                self.assertEqual(self.select().mode, "Unknown")
        self.record["jobs"]["snapshots"] = "stale"
        self.assertEqual(self.select().mode, "Unknown")
        self.command.side_effect = None
        self.command.return_value = {}
        self.assertEqual(self.select().mode, "Unknown")
        self.command.side_effect = subprocess.CalledProcessError(
            1, "circleci-artifacts"
        )
        with self.assertRaises(subprocess.CalledProcessError):
            self.select().mode
