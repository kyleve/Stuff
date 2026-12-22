from datetime import date
import json
import subprocess
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit
from uuid import uuid4

from Tools.Reports import ci_cost_circleci
from Tools.Reports.ci_cost_circleci import Check


def page(*items, token=None):
    return json.dumps({"items": items, "next_page_token": token})


class CircleCICostTests(unittest.TestCase):
    start, end = date(2026, 11, 16), date(2026, 12, 21)
    discovery = page({"name": "iOS CI"}, {"name": "Select workflows"})
    setup = {
        "id": "11111111-1111-4111-8111-111111111111",
        "created_at": "2026-11-16T00:00:00Z",
        "stopped_at": "2026-11-16T00:00:07Z",
        "status": "success",
        "credits_used": 1,
    }

    def read(self, *responses):
        with patch("subprocess.check_output", side_effect=responses) as command:
            runs = list(
                ci_cost_circleci.workflows(self.start, self.end, "circleci/org/project")
            )
        for call in command.call_args_list:
            self.assertEqual(call.args[0][:2], ["circleci", "api"])
        return runs, [urlsplit(c.args[0][-1]) for c in command.call_args_list]

    def test_discovery_and_runs_paginate_across_all_branches(self):
        failed = dict(
            self.setup,
            id="22222222-2222-4222-8222-222222222222",
            created_at="2026-12-21T00:59:59.999+01:00",
            stopped_at="2026-12-21T00:02:00Z",
            status="failed",
            credits_used=43,
        )
        canceled = dict(
            failed,
            id="33333333-3333-4333-8333-333333333333",
            status="canceled",
            credits_used=0,
        )
        runs, urls = self.read(
            page({"name": "Old / renamed"}, token="d+"),
            self.discovery,
            page(),
            page(self.setup),
            page(failed, token="/t="),
            page(canceled),
        )
        self.assertEqual(
            runs,
            [
                (self.start, "Select workflows", 1, "success", self.setup["id"]),
                (date(2026, 12, 20), "iOS CI", 43, "failed", failed["id"]),
                (date(2026, 12, 20), "iOS CI", 0, "canceled", canceled["id"]),
            ],
        )
        self.assertEqual(urls[0].path, "api/v2/insights/circleci/org/project/workflows")
        self.assertEqual(urls[2].path, urls[0].path + "/Old%20%2F%20renamed")
        self.assertEqual(urls[-1].path, urls[0].path + "/iOS%20CI")
        for url, token in zip(urls, [None, "d+", None, None, None, "/t="]):
            params = parse_qs(url.query)
            self.assertEqual(params["all-branches"], ["true"])
            self.assertEqual(params.get("page-token"), [token] if token else None)
        self.assertEqual(parse_qs(urls[0].query)["reporting-window"], ["last-90-days"])
        for url in urls[2:]:
            self.assertEqual(
                parse_qs(url.query)["start-date"], ["2026-11-16T00:00:00Z"]
            )
            self.assertEqual(parse_qs(url.query)["end-date"], ["2026-12-21T00:00:00Z"])

    def test_terminal_provider_errors_still_count(self):
        for status in ("error", "unauthorized"):
            with self.subTest(status=status):
                run = dict(
                    self.setup, id="44444444-4444-4444-8444-444444444444", status=status
                )
                rows, _ = self.read(self.discovery, page(self.setup), page(run))
                self.assertEqual(rows[-1], (self.start, "iOS CI", 1, status, run["id"]))

    def test_partial_or_duplicate_history_fails(self):
        for pages in [
            [page()],
            [page({"name": "iOS CI"}, {"name": "iOS CI"})],
            [json.dumps({"items": []})],
            [page(token="again"), page(token="again")],
            [self.discovery, page(self.setup), page()],
            [self.discovery, page(self.setup), page(self.setup)],
        ]:
            with self.subTest(pages=pages), self.assertRaises(ValueError):
                self.read(*pages)
        with self.assertRaises(subprocess.CalledProcessError):
            self.read(self.discovery, subprocess.CalledProcessError(1, "circleci"))

    def test_invalid_run_cannot_reduce_totals(self):
        for edit in [
            {"id": "invalid"},
            {"created_at": "2026-11-15T23:59:59Z"},
            {
                "created_at": "2026-12-21T00:00:00Z",
                "stopped_at": "2026-12-21T00:01:00Z",
            },
            {"stopped_at": "2026-11-15T23:59:59Z"},
            {"created_at": "2026-11-16T00:00:00"},
            {"status": "running"},
            {"credits_used": True},
            {"credits_used": -1},
            {"credits_used": None},
        ]:
            with self.subTest(edit=edit), self.assertRaises(ValueError):
                self.read(self.discovery, page({**self.setup, **edit}))


class PullRequestCostTests(unittest.TestCase):
    start, end = date(2026, 11, 16), date(2026, 12, 21)
    project = {"id": "11111111-1111-4111-8111-111111111111"}
    created = "2026-11-16T00:00:00Z"

    def setUp(self):
        self.prices = []

    def workflow(self, credits, *, name="iOS CI", status="success", seconds=30):
        key = str(uuid4())
        self.prices.append((self.start, name, credits, status, key))
        return {
            "id": key,
            "name": name,
            "created_at": self.created,
            "ended_at": f"2026-11-16T00:00:{seconds:02d}Z",
        }

    def setup_workflow(self):
        return self.workflow(1, name="Select workflows", seconds=7)

    def run_record(self, *items, number=806, event="pull_request", revision="a" * 40):
        vcs = {"revision": revision}
        if event == "pull_request":
            vcs["pull_requests"] = [{"number": number}]
        return {
            "id": str(uuid4()),
            "references": {
                "project": self.project,
                "event": {"attributes": {"type": event, "vcs": vcs}},
            },
            "attributes": {
                "created_at": self.created,
                "workflows": {
                    "items": list(items),
                    "total_count": len(items),
                    "is_truncated": False,
                },
            },
        }

    def read(self, *pages):
        responses = [json.dumps(p) for p in (self.project, *pages)]
        with patch("subprocess.check_output", side_effect=responses) as command:
            rows = list(
                ci_cost_circleci.pr_checks(
                    self.start, self.end, "circleci/org/project", self.prices
                )
            )
        return rows, [call.args[0][2:] for call in command.call_args_list]

    def test_one_check_includes_setup_and_retries_within_the_window(self):
        skipped = self.run_record()
        skipped["attributes"] = {
            "created_at": self.created,
            "current_outcome": "not_run",
        }
        run = self.run_record(
            self.setup_workflow(),
            self.workflow(43, status="failed", seconds=15),
            self.workflow(8, status="canceled", seconds=40),
            self.workflow(17),
            self.workflow(500, name="Archive", seconds=55),
            dict(
                self.workflow(30),
                created_at="2026-12-21T00:00:00Z",
                ended_at="2026-12-21T00:00:30Z",
            ),
        )
        rows, (lookup, first, second) = self.read(
            {"data": [skipped], "page": {"next": "more"}}, {"data": [run]}
        )
        self.assertEqual(
            rows,
            [Check(self.start, 806, 69, 40, 30, "Unknown", canceled=8, failed=43)],
        )
        self.assertEqual(lookup, ["api/v2/project/circleci/org/project"])
        self.assertEqual(first[:2], ["runs/search", "--data"])
        query = json.loads(first[2])
        self.assertEqual(
            query["scope"],
            {
                "project_ids": [self.project["id"]],
                "from": self.created,
                "to": "2026-12-21T00:00:00Z",
            },
        )
        self.assertEqual(query["filter"], 'pipeline.event.name == "pull_request"')
        self.assertEqual(query["include"], ["workflows.jobs"])
        self.assertEqual(json.loads(second[2])["page"]["cursor"], "more")

    def test_setup_alone_has_no_native_success(self):
        rows, _ = self.read({"data": [self.run_record(self.setup_workflow())]})
        self.assertEqual(rows, [Check(self.start, 806, 1, 7, None, "Unknown")])

    def test_mixed_retries_use_first_success_and_have_no_comparable_scope(self):
        run = self.run_record(
            self.setup_workflow(), self.workflow(17, seconds=50), self.workflow(5)
        )
        with patch.object(
            ci_cost_circleci, "selection", side_effect=["Full", "Affected"]
        ):
            rows, _ = self.read({"data": [run]})
        self.assertEqual(rows, [Check(self.start, 806, 23, 50, 30, "Unknown")])

    def test_only_clean_full_controls_at_same_revision_contribute_to_median(self):
        run = self.run_record(self.setup_workflow(), self.workflow(17))

        def control(credits, *extra, **kwargs):
            return self.run_record(
                self.setup_workflow(),
                self.workflow(credits),
                *extra,
                event="api",
                **kwargs,
            )

        unverified = control(400)
        controls = [
            control(30),
            control(50),
            control(200),
            unverified,
            control(500, revision="b" * 40),
            control(600, self.workflow(1, status="failed")),
        ]
        modes = {run["id"]: "Affected", unverified["id"]: "Unknown"}
        with patch.object(
            ci_cost_circleci, "selection", lambda r, w: modes.get(r["id"], "Full")
        ):
            rows, calls = self.read({"data": [run]}, {"data": controls})
        self.assertEqual(
            rows,
            [Check(self.start, 806, 18, 30, 30, "Affected", control=51)],
        )
        self.assertEqual(
            json.loads(calls[-1][2])["filter"],
            'pipeline.event.name == "api" and pipeline.parameters.manual_full_gate == "true"',
        )

    def test_unmatched_or_retried_affected_check_has_no_savings_estimate(self):
        run = self.run_record(self.setup_workflow(), self.workflow(17))
        retry = self.run_record(
            self.setup_workflow(), self.workflow(17), self.workflow(2, status="failed")
        )
        with patch.object(ci_cost_circleci, "selection", return_value="Affected"):
            unmatched, _ = self.read({"data": [run]}, {"data": []})
            retried, _ = self.read({"data": [retry]})
        self.assertIsNone(unmatched[0].control)
        self.assertIsNone(retried[0].control)

    def test_truncated_workflows_are_replaced_by_the_full_paginated_list(self):
        setup = self.setup_workflow()
        run = self.run_record(setup)
        run["attributes"]["workflows"].update(is_truncated=True, total_count=2)

        def item(attrs):
            return {
                "id": attrs.pop("id"),
                "attributes": attrs,
                "references": {"run": {"id": run["id"]}},
            }

        rows, calls = self.read(
            {"data": [run]},
            {"data": [item(setup.copy())], "page": {"next": "/t+"}},
            {"data": [item(self.workflow(43, status="failed"))]},
        )
        self.assertEqual(
            rows,
            [Check(self.start, 806, 44, 30, None, "Unknown", failed=43)],
        )
        query = parse_qs(urlsplit(calls[-1][0]).query)
        self.assertEqual(query["filter[run_id]"], [run["id"]])
        self.assertEqual(query["page[cursor]"], ["/t+"])

    def test_invalid_trigger_or_unmatched_charges_fail_the_audit(self):
        setup = self.setup_workflow()
        for run in [
            self.run_record(setup, number=True),
            self.run_record(setup, event="push"),
            self.run_record(setup, setup),
            self.run_record(dict(setup, ended_at="2026-11-15T23:59:59Z")),
            self.run_record(dict(setup, name="iOS CI")),
            self.run_record(dict(setup, id="88888888-8888-4888-8888-888888888888")),
        ]:
            with self.subTest(run=run), self.assertRaises(ValueError):
                self.read({"data": [run]})
