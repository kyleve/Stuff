from datetime import date
import json
import subprocess
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit
from uuid import uuid4

from Tools.Reports import ci_cost_circleci
from Tools.Reports.ci_cost_circleci import Check, OutsideFull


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
                ci_cost_circleci._workflows(
                    self.start, self.end, "circleci/org/project", []
                )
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

    def test_history_after_workflow_consolidation(self):
        # A quiet window can have validation charges without a bottom PR.
        for name in (
            "iOS CI",
            "PR validation",
            "Upper lint",
            "Manual validation",
            "Main validation",
        ):
            with self.subTest(name=name):
                rows, _ = self.read(page({"name": name}), page(self.setup))
                self.assertEqual(rows[0][1], name)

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
        vcs = {
            "revision": revision,
            "target_repository_url": "https://github.com/kyleve/Stuff",
        }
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
        with (
            patch("subprocess.check_output", side_effect=responses) as command,
            patch.object(ci_cost_circleci, "_workflows", return_value=self.prices),
        ):
            self.workflows, rows = ci_cost_circleci.collect(
                self.start, self.end, "circleci/org/project"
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
            dict(
                self.workflow(30),
                created_at="2026-12-21T00:00:00Z",
                ended_at="2026-12-21T00:00:30Z",
            ),
        )
        self.prices.pop()  # The last attempt starts after the Insights cutoff.
        rows, (lookup, first, second) = self.read(
            {"data": [skipped], "page": {"next": "more"}}, {"data": [run]}
        )
        self.assertEqual(
            rows,
            [
                OutsideFull(self.start, 806, "No workflow evidence", None),
                Check(
                    self.start,
                    806,
                    69,
                    40,
                    30,
                    canceled=8,
                    failed=43,
                ),
            ],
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
        self.assertNotIn("filter", query)
        self.assertEqual(query["include"], ["workflows"])
        self.assertEqual(json.loads(second[2])["page"]["cursor"], "more")

    def test_setup_alone_has_no_native_success(self):
        run = self.run_record(self.setup_workflow())
        rows, _ = self.read({"data": [run]})
        self.assertEqual(
            rows,
            [
                Check(
                    self.start,
                    806,
                    1,
                    7,
                    None,
                )
            ],
        )

    def test_planning_and_validation_share_elapsed_time_and_charge_every_attempt(self):
        plan = self.workflow(99, name="Plan iOS", seconds=14)
        first = dict(
            self.workflow(20, name="PR validation", seconds=23, status="failed"),
            created_at="2026-11-16T00:00:13Z",
        )
        retry = dict(
            self.workflow(501, name="PR validation", seconds=42),
            created_at="2026-11-16T00:00:26Z",
        )
        upper = self.run_record(
            self.workflow(1, name="Prepare workflow"),
            self.workflow(30, name="Upper lint"),
        )
        canceled = self.run_record(
            self.workflow(14, name="Plan iOS", status="canceled", seconds=8)
        )
        interrupted = self.run_record(self.workflow(102, name="Plan iOS", seconds=16))
        rows, _ = self.read(
            {
                "data": [
                    self.run_record(plan, first, retry),
                    upper,
                    canceled,
                    interrupted,
                ]
            }
        )
        self.assertEqual(
            rows,
            [
                Check(self.start, 806, 620, 42, 42, failed=20),
                OutsideFull(self.start, 806, "Upper lint", 31),
                Check(self.start, 806, 14, 8, None, canceled=14),
                Check(self.start, 806, 102, 16, None),
            ],
        )

    def test_late_validation_cannot_pass_a_different_planner_attempt(self):
        run = self.run_record(
            self.workflow(5, name="Plan iOS", status="failed", seconds=10),
            dict(
                self.workflow(33, name="PR validation", seconds=30),
                created_at="2026-11-16T00:00:09Z",
            ),
            dict(
                self.workflow(7, name="Plan iOS", seconds=23),
                created_at="2026-11-16T00:00:13Z",
            ),
        )
        [row], _ = self.read({"data": [run]})
        self.assertEqual(row, Check(self.start, 806, 45, 30, None, failed=5))

    def test_single_validation_workflow_counts_without_a_setup(self):
        run = self.run_record(self.workflow(17, seconds=50), self.workflow(5))
        rows, _ = self.read({"data": [run]})
        self.assertEqual(rows, [Check(self.start, 806, 22, 50, 30)])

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
            [
                Check(
                    self.start,
                    806,
                    44,
                    30,
                    None,
                    failed=43,
                )
            ],
        )
        query = parse_qs(urlsplit(calls[3][0]).query)
        self.assertEqual(query["filter[run_id]"], [run["id"]])
        self.assertEqual(query["page[cursor]"], ["/t+"])
        self.assertEqual(len(calls), 4)

    def test_invalid_trigger_or_unmatched_charges_fail_the_audit(self):
        setup = self.setup_workflow()
        for run in [
            self.run_record(setup, number=True),
            self.run_record(setup, event="unknown"),
            self.run_record(setup, setup),
            self.run_record(dict(setup, ended_at="2026-11-15T23:59:59Z")),
            self.run_record(dict(setup, name="iOS CI")),
            self.run_record(dict(setup, id="88888888-8888-4888-8888-888888888888")),
        ]:
            with self.subTest(run=run), self.assertRaises(ValueError):
                self.read({"data": [run]})

    def test_prior_workflows_include_web_failures_and_retries(self):
        native = self.workflow(2, seconds=5)
        first = self.workflow(100, name="Web CI", status="failed", seconds=20)
        setup = self.setup_workflow()
        run = self.run_record(setup, native, first)
        [check], _ = self.read({"data": [run]})
        self.assertIsNone(check.success)
        self.assertEqual((check.credits, check.failed), (103, 100))
        second = self.workflow(80, name="Web CI", seconds=42)
        run = self.run_record(setup, native, first, second)
        [check], _ = self.read({"data": [run]})
        self.assertEqual((check.success, check.credits), (42, 183))

    def test_web_retry_can_supersede_a_green_result_before_native_finishes(self):
        first = self.workflow(10, name="Web CI", seconds=12)
        retry = self.workflow(11, name="Web CI", status="canceled", seconds=20)
        retry["created_at"] = "2026-11-16T00:00:14Z"
        run = self.run_record(self.setup_workflow(), self.workflow(1), first, retry)
        [check], _ = self.read({"data": [run]})
        self.assertIsNone(check.success)
        self.assertEqual(check.canceled, 11)

    def test_new_workflow_has_charges_before_it_appears_in_insights_summary(self):
        control = self.workflow(100, seconds=27)
        trial = self.workflow(125, name="PR validation")
        run = self.run_record(control, trial)

        def charge(item, amount):
            return page(
                {
                    **item,
                    "credits_used": amount,
                    "status": "success",
                    "stopped_at": item["ended_at"],
                }
            )

        with patch(
            "subprocess.check_output",
            side_effect=[
                json.dumps(self.project),
                json.dumps({"data": [run]}),
                page({"name": "iOS CI"}),
                charge(trial, 125),
                charge(control, 100),
            ],
        ):
            workflows, checks = ci_cost_circleci.collect(
                self.start, self.end, "circleci/org/project"
            )
        self.assertEqual(
            {name: credits for _, name, credits, _, _ in workflows},
            {"iOS CI": 100, "PR validation": 125},
        )
        self.assertEqual(
            checks,
            [
                OutsideFull(self.start, 806, "Comparison", 125),
                Check(self.start, 806, 100, 27, 27),
            ],
        )

    def test_only_the_control_can_pass_until_the_switch(self):
        comparison = self.run_record(
            self.workflow(8, status="failed"),
            self.workflow(7, name="PR validation"),
        )
        upper = self.run_record(self.workflow(1, name="Upper lint"))
        promoted = self.run_record(
            self.workflow(2, name="PR validation", status="canceled", seconds=9),
            self.workflow(6, name="PR validation"),
        )
        reverted = self.run_record(self.workflow(10))
        rows, _ = self.read({"data": [comparison, upper, promoted, reverted]})
        self.assertEqual(
            rows,
            [
                OutsideFull(self.start, 806, "Comparison", 7),
                Check(self.start, 806, 8, 30, None, failed=8),
                OutsideFull(self.start, 806, "Upper lint", 1),
                Check(self.start, 806, 8, 30, 30, canceled=2),
                Check(self.start, 806, 10, 30, 30),
            ],
        )

    def test_only_a_retry_from_before_the_window_can_lack_a_pipeline(self):
        # A renamed attempt may disappear from search as well as the job map.
        lost = self.workflow(11516, name="Renamed", status="failed")
        run = self.run_record(self.workflow(100, name="PR validation"))
        responses = [{"data": [run]}, {"pipeline_id": run["id"]}]
        with self.assertRaisesRegex(ValueError, lost["id"]):
            self.read(*responses, {"id": run["id"], "created_at": self.created})
        previous = str(uuid4())
        rows, _ = self.read(
            responses[0],
            {"pipeline_id": previous},
            {"id": previous, "created_at": "2026-11-15T23:59:59Z"},
        )
        self.assertEqual(rows, [Check(self.start, 806, 100, 30, 30)])

    def test_main_workflow_after_midnight_keeps_the_previous_pipelines_trigger(self):
        self.workflow(8000, name="Full main validation")
        previous = str(uuid4())
        checks, _ = self.read(
            {"data": []},
            {"pipeline_id": previous},
            {"id": previous, "created_at": "2026-11-15T23:59:59Z"},
            {"pipeline.id": previous, "pipeline.event.name": "push"},
        )
        self.assertEqual(checks, [])
        [charge] = self.workflows
        self.assertEqual(charge[1:3], ("Full main validation (push)", 8000))

    def test_main_pushes_and_daily_checks_are_separate_from_pr_charges(self):
        runs = [
            self.run_record(
                self.workflow(30, name="Plan iOS"),
                self.workflow(5000, name="PR validation"),
            ),
            self.run_record(
                self.workflow(30, name="Plan iOS"),
                self.workflow(2000, name="Selected main validation"),
                event="push",
            ),
            self.run_record(
                self.workflow(30, name="Plan iOS"),
                self.workflow(8000, name="Full main validation"),
                event="push",
            ),
            self.run_record(
                self.workflow(2, name="Prepare workflow"),
                self.workflow(8000, name="Full main validation"),
                self.workflow(3000, name="Daily Where Audiences"),
                event="schedule",
            ),
        ]
        rows, _ = self.read({"data": runs})
        self.assertEqual(rows, [Check(self.start, 806, 5030, 30, 30)])
        self.assertCountEqual(
            [(name, cost) for _, name, cost, _, _ in self.workflows],
            [
                ("Plan iOS (pull_request)", 30),
                ("PR validation", 5000),
                ("Plan iOS (push)", 30),
                ("Selected main validation", 2000),
                ("Plan iOS (push)", 30),
                ("Full main validation (push)", 8000),
                ("Prepare workflow (schedule)", 2),
                ("Full main validation (schedule)", 8000),
                ("Daily Where Audiences", 3000),
            ],
        )

    def test_a_success_on_another_trigger_cannot_count_as_validation(self):
        for name, event in (
            ("PR validation", "api"),
            ("Upper lint", "push"),
            ("Manual validation", "push"),
            ("Selected main validation", "api"),
            ("Full main validation", "pull_request"),
        ):
            with self.subTest(name=name), self.assertRaisesRegex(ValueError, name):
                self.prices.clear()
                run = self.run_record(self.workflow(20, name=name), event=event)
                self.read({"data": [run]})

    def test_a_missing_control_cannot_pass_as_a_new_only_pr(self):
        control = self.workflow(11516, status="failed")
        trial = self.run_record(self.workflow(100, name="PR validation"))
        main = self.run_record(self.workflow(7), event="push")
        manual = self.run_record(self.workflow(11), event="api")
        with self.assertRaisesRegex(ValueError, control["id"]):
            self.read(
                {"data": [trial, main, manual]},
                {"pipeline_id": trial["id"]},
                {"id": trial["id"], "created_at": self.created},
            )
        trial["attributes"]["workflows"].update(
            items=[control, *trial["attributes"]["workflows"]["items"]], total_count=2
        )
        rows, _ = self.read({"data": [trial, main, manual]})
        self.assertEqual(
            rows,
            [
                OutsideFull(self.start, 806, "Comparison", 100),
                Check(self.start, 806, 11516, 30, None, failed=11516),
            ],
        )

    def test_renamed_failure_cannot_disappear_behind_green_retry(self):
        run = self.run_record(
            self.workflow(100, name="Renamed", status="failed"),
            self.workflow(2, name="PR validation"),
        )
        with self.assertRaisesRegex(ValueError, "Renamed"):
            self.read({"data": [run]})

    def test_duplicate_charge_does_not_disappear_from_lookup(self):
        setup = self.setup_workflow()
        self.prices.append(self.prices[0])
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            self.read({"data": [self.run_record(setup)]})

    def test_preceding_week_owns_retry_that_crosses_monday(self):
        late = self.workflow(10, name="Web CI")
        late.update(created_at="2026-11-23T00:00:00Z", ended_at="2026-11-23T00:01:00Z")
        day, name, credits, status, key = self.prices[0]
        self.prices[0] = (date(2026, 11, 23), name, credits, status, key)
        run = self.run_record(self.setup_workflow(), self.workflow(8), late)
        [check], _ = self.read({"data": [run]})
        self.assertEqual(check.day, day)
        self.assertEqual(check.credits, 19)
        self.assertEqual(check.success, 7 * 24 * 3600 + 60)
