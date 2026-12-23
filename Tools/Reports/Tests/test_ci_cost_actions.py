"""Offline tests for the Actions history query and timing measure."""

from datetime import date
import json
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit

from Tools.Reports import ci_cost_actions as actions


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
