from datetime import date
import json
import subprocess
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit

from Tools import ci_cost_circleci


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
    pipeline = "22222222-2222-4222-8222-222222222222"
    created = "2026-11-16T00:00:00Z"
    prices = [
        (
            start,
            "Select workflows",
            1,
            "success",
            "33333333-3333-4333-8333-333333333333",
        ),
        (start, "iOS CI", 43, "failed", "44444444-4444-4444-8444-444444444444"),
        (start, "iOS CI", 17, "success", "55555555-5555-4555-8555-555555555555"),
        (start, "Archive", 500, "success", "66666666-6666-4666-8666-666666666666"),
    ]

    def workflow(self, index):
        _, name, _, _, key = self.prices[index]
        return {"id": key, "name": name, "created_at": self.created}

    def run_record(self, *items, number=806, event="pull_request"):
        trigger = {"type": event, "vcs": {"pull_requests": [{"number": number}]}}
        return {
            "id": self.pipeline,
            "references": {"project": self.project, "event": {"attributes": trigger}},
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
        skipped["id"] = "77777777-7777-4777-8777-777777777777"
        skipped["attributes"] = {
            "created_at": self.created,
            "current_outcome": "not_run",
        }
        later = dict(self.workflow(2), created_at="2026-12-21T00:00:00Z")
        run = self.run_record(*(self.workflow(i) for i in range(4)), later)
        rows, (lookup, first, second) = self.read(
            {"data": [skipped], "page": {"next": "more"}}, {"data": [run]}
        )
        self.assertEqual(rows, [(self.start, 806, 61)])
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
        self.assertEqual(query["include"], ["workflows"])
        self.assertEqual(json.loads(second[2])["page"]["cursor"], "more")

    def test_truncated_workflows_are_replaced_by_the_full_paginated_list(self):
        run = self.run_record(self.workflow(0))
        run["attributes"]["workflows"].update(is_truncated=True, total_count=2)

        def item(index):
            attrs = self.workflow(index)
            return {
                "id": attrs.pop("id"),
                "attributes": attrs,
                "references": {"run": {"id": self.pipeline}},
            }

        rows, calls = self.read(
            {"data": [run]},
            {"data": [item(0)], "page": {"next": "/t+"}},
            {"data": [item(1)]},
        )
        self.assertEqual(rows, [(self.start, 806, 44)])
        query = parse_qs(urlsplit(calls[-1][0]).query)
        self.assertEqual(query["filter[run_id]"], [self.pipeline])
        self.assertEqual(query["page[cursor]"], ["/t+"])

    def test_invalid_trigger_or_unmatched_charges_fail_the_audit(self):
        setup = self.workflow(0)
        for run in [
            self.run_record(setup, number=True),
            self.run_record(setup, event="push"),
            self.run_record(setup, setup),
            self.run_record(dict(setup, name="iOS CI")),
            self.run_record(dict(setup, id="88888888-8888-4888-8888-888888888888")),
        ]:
            with self.subTest(run=run), self.assertRaises(ValueError):
                self.read({"data": [run]})
