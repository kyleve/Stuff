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
                (self.start, "Select workflows", 1, "success"),
                (date(2026, 12, 20), "iOS CI", 43, "failed"),
                (date(2026, 12, 20), "iOS CI", 0, "canceled"),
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
                self.assertEqual(rows[-1], (self.start, "iOS CI", 1, status))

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
