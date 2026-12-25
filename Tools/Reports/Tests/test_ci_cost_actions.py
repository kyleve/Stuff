"""Offline tests for the Actions history query and timing measure."""

from datetime import date
import json
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit

from Tools.Reports.Sources import ci_cost_actions as actions


START = date(2026, 12, 14)
END = date(2026, 12, 21)
RUN = {
    "id": 1,
    "run_attempt": 1,
    "name": "CI",
    "status": "completed",
    "created_at": "2026-12-20T23:59:59Z",
    "run_started_at": "2026-12-21T01:00:00Z",
    "updated_at": "2026-12-21T01:05:41Z",
}


def response(count, items):
    return {"total_count": count, "workflow_runs": items}


class ActionsTests(unittest.TestCase):
    @patch.object(actions.subprocess, "check_output")
    def test_split_busy_day_and_count_latest_attempt_across_midnight(self, get):
        get.side_effect = [
            json.dumps(response(1089, [])),
            *(
                json.dumps(
                    response(
                        size,
                        [
                            dict(RUN, id=base + n, created_at=created)
                            for n in range(start, min(start + 100, size))
                        ],
                    )
                )
                for base, size, created in [
                    (0, 500, "2026-12-20T11:00:00Z"),
                    (500, 589, RUN["created_at"]),
                ]
                for start in range(0, size, 100)
            ),
        ]
        day = date(2026, 12, 20)
        self.assertEqual(list(actions.workflows(day, END)), [(day, "CI", 341)] * 1089)
        self.assertEqual(
            [
                parse_qs(urlsplit(call.args[0][-1]).query)["created"][0]
                for call in (
                    get.call_args_list[0],
                    get.call_args_list[1],
                    get.call_args_list[6],
                )
            ],
            [
                "2026-12-20T00:00:00Z..2026-12-20T23:59:59Z",
                "2026-12-20T00:00:00Z..2026-12-20T11:59:59Z",
                "2026-12-20T12:00:00Z..2026-12-20T23:59:59Z",
            ],
        )

    @patch.object(actions, "page")
    def test_split_cannot_lose_runs(self, page):
        page.side_effect = [response(1089, []), response(0, []), response(1, [RUN])]
        with self.assertRaisesRegex(ValueError, "after splitting"):
            list(actions.workflows(START, END))

    @patch.object(actions, "page")
    def test_page_boundary_and_inconsistent_history(self, page):
        first = response(101, [dict(RUN, id=i) for i in range(100)])
        page.side_effect = [first, response(101, [dict(RUN, id=100)])]
        self.assertEqual(len(list(actions.workflows(START, END))), 101)
        self.assertEqual(page.call_args.args[-1], 2)
        for second in [response(101, []), response(100, []), response(101, [RUN])]:
            with self.subTest(second=second), self.assertRaises(ValueError):
                page.side_effect = [first, second]
                list(actions.workflows(START, END))

    @patch.object(actions, "page")
    @patch.object(actions.subprocess, "check_output")
    def test_retries_are_counted_and_unfinished_runs_are_visible(self, get, page):
        page.return_value = response(
            2, [dict(RUN, run_attempt=2), dict(RUN, id=2, status="queued")]
        )
        get.return_value = json.dumps(dict(RUN, updated_at="2026-12-21T01:01:00Z"))
        self.assertEqual(
            [seconds for _, _, seconds in actions.workflows(START, END)],
            [341, 60, None],
        )
        self.assertTrue(get.call_args.args[0][-1].endswith("/runs/1/attempts/1"))
        get.return_value = json.dumps(dict(RUN, id=42))
        with self.assertRaisesRegex(ValueError, "Unexpected"):
            list(actions.workflows(START, END))

    @patch.object(actions, "page")
    def test_invalid_duration(self, page):
        for edit in (
            {"created_at": "2026-12-21T00:00:00Z"},
            {"updated_at": "2026-12-21T00:59:00Z"},
            {"name": ""},
        ):
            with self.subTest(edit=edit), self.assertRaises(ValueError):
                page.return_value = response(1, [dict(RUN, **edit)])
                list(actions.workflows(START, END))


class AttemptDiagnosticsTests(unittest.TestCase):
    def setUp(self):
        self.run = dict(
            RUN,
            head_sha="a" * 40,
            repository=dict(full_name="kyleve/Stuff"),
            event="pull_request",
            path=".github/workflows/ci.yml",
            pull_requests=[],
        )
        self.names = actions.jobs_config()["github_actions"]
        self.jobs = {
            name: {
                "id": i,
                "run_id": 1,
                "run_attempt": 1,
                "name": name,
                "status": "completed",
                "conclusion": "success",
                "head_sha": "a" * 40,
                "steps": [],
            }
            for i, name in enumerate(
                (
                    self.names["classifier"],
                    *self.names["workers"],
                    *self.names["nightly_jobs"].values(),
                )
            )
        }
        self.classifier = self.jobs[self.names["classifier"]]
        self.classifier["steps"] = [
            {"name": label, "status": "completed", "conclusion": "success"}
            for label in (
                f"Check agent guidance for PR #806 on tree {'b' * 40}",
                f"PR base {'c' * 40}",
                f"PR checkout {'d' * 40}",
                "Verify CI selection native",
            )
        ]
        self.host = self.jobs[self.names["job_names"]["test-macos"]]
        common = dict(
            version=1,
            provider="github",
            repository="kyleve/Stuff",
            pr="806",
            run="1",
            attempt="1",
            base="c" * 40,
            head="a" * 40,
            checkout="d" * 40,
            policy_revision="d" * 40,
            examples=[],
        )
        self.classification = dict(
            common,
            stage="classification",
            job="changes",
            requested_scope="native",
            reason="native",
        )
        self.preview = dict(
            common,
            stage="preview",
            job="test-macos",
            requested_scope="affected",
            reason="affected",
        )
        self.artifacts = {
            (1, 1, name): [dict(name=name, workflow_run=dict(id=1, head_sha="a" * 40))]
            for name in ("classification", "ownership", "web-verification")
        }
        self.ownership = {"preview.json": self.preview}
        self.records = {
            "classification": {"classification.json": self.classification},
            "ownership": self.ownership,
            "web-verification": {
                "verification.json": dict(
                    pr="806",
                    base="c" * 40,
                    tree="b" * 40,
                    revision="a" * 40,
                    run="1",
                    attempt="1",
                    verified=True,
                )
            },
        }

    def observe(self):
        page = dict(jobs=list(self.jobs.values()), total_count=len(self.jobs))
        with (
            patch.object(actions, "_api", return_value=page),
            patch.object(
                actions,
                "github_records",
                side_effect=lambda artifact, _: self.records[artifact["name"]],
            ),
        ):
            return actions._observe(START, 30, self.run, self.artifacts)

    def test_current_pull_request_head_does_not_overwrite_original_attempt(self):
        self.run["pull_requests"] = [dict(number=806, head={"sha": "f" * 40})]
        result = self.observe()
        self.assertTrue(result.complete)
        self.assertEqual([d.reason for d in result.decisions], ["native", "affected"])
        self.assertEqual(result.web["tree"], "b" * 40)
        self.records["web-verification"]["verification.json"]["tree"] = "f" * 40
        self.assertIsNone(self.observe().web)
        self.classifier["head_sha"] = "d" * 40
        self.assertFalse(self.observe().complete)

    def test_invalid_model_records_a_failure_without_emitting_selection_outputs(self):
        self.classification.update(reason="unavailable_models", requested_scope="full")
        self.classifier["conclusion"] = "failure"
        self.classifier["steps"][-1].update(
            name="Verify CI selection ", conclusion="skipped"
        )
        selection = dict(
            name="Select validation for this checkout",
            status="completed",
            conclusion="failure",
        )
        self.classifier["steps"].append(selection)
        for reason in ("unavailable_models", "invalid_policy"):
            with self.subTest(reason=reason):
                self.classification["reason"] = reason
                selection["conclusion"] = "failure"
                self.assertIn(
                    reason, [item.reason for item in self.observe().decisions]
                )
                selection["conclusion"] = "success"
                self.assertNotIn(
                    reason, [item.reason for item in self.observe().decisions]
                )

    def test_a_failed_host_job_does_not_imply_a_violation(self):
        self.host["conclusion"] = "failure"
        self.assertFalse(any(d.fallback for d in self.observe().decisions))
        self.preview.update(reason="unsafe_omission", requested_scope="full")
        result = self.observe()
        self.assertTrue(result.complete)
        self.assertTrue(result.decisions[1].fallback)
        self.assertEqual(result.decisions[1].stage, "preview")

    def test_inventory_fallback_and_missing_proof(self):
        self.preview.update(reason="unavailable_evidence", requested_scope="full")
        self.assertFalse(self.observe().complete)
        self.ownership["inventory.json"] = dict(
            self.preview, stage="inventory", reason="inventory"
        )
        self.assertTrue(self.observe().complete)
        self.artifacts[1, 1, "ownership"] *= 2
        self.assertFalse(self.observe().complete)

    def test_skipped_host_does_not_require_a_mac_artifact(self):
        self.host["conclusion"] = "skipped"
        self.artifacts.pop((1, 1, "ownership"))
        self.assertFalse(self.observe().complete)
        self.classification.update(reason="tools", requested_scope="tools")
        self.classifier["steps"][-1]["name"] = "Verify CI selection tools"
        self.assertTrue(self.observe().complete)

    def test_stale_marker_attempt_or_ambiguous_record_is_unknown(self):
        for changes in (
            {"attempt": "2"},
            {"job": "changes"},
            {"pr": "7"},
            {"checkout": "e" * 40},
            {"head": "d" * 40},
            {"reason": "missing"},
        ):
            with self.subTest(changes=changes), patch.dict(self.preview, changes):
                self.assertFalse(self.observe().complete)
        self.classifier["steps"].append(self.classifier["steps"][0])
        self.assertFalse(self.observe().complete)

    def test_artifact_listing_stops_on_incomplete_pages(self):
        with patch.object(
            actions, "_api", return_value={"total_count": 1, "artifacts": []}
        ):
            with self.assertRaisesRegex(ValueError, "Incomplete"):
                actions._artifacts({1})

    def test_attempt_attribution_retains_elapsed_seconds_and_original_id(self):
        with (
            patch.object(actions, "page", return_value=response(1, [self.run])),
            patch.object(actions, "_artifacts", return_value={}),
        ):
            observations = []
            rows = list(actions.workflows(START, END, observations))
        self.assertEqual(rows, [(date(2026, 12, 20), "CI", 341)])
        [entry] = observations
        self.assertEqual((entry.run, entry.attempt, entry.seconds), (1, 1, 341))
        self.assertFalse(entry.complete)
