from datetime import date
import json
import subprocess
import unittest
from unittest.mock import patch
from urllib.parse import parse_qs, urlsplit
from uuid import uuid4

from Tools.Reports.Sources import ci_cost_circleci
from Tools.Reports.Sources.ci_cost_circleci import Check
from Tools.Reports.Sources.ci_cost_selection import Native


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
        self.proofs = []
        self.artifacts = {}
        fetch = patch.object(
            ci_cost_circleci,
            "circle_records",
            side_effect=lambda job, names: self.artifacts.get(job, {}),
        )
        self.fetch = fetch.start()
        self.addCleanup(fetch.stop)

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
        with patch("subprocess.check_output", side_effect=responses) as command:
            rows = list(
                ci_cost_circleci.pr_checks(
                    self.start,
                    self.end,
                    "circleci/org/project",
                    self.prices,
                    proofs=self.proofs,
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
            [
                Check(
                    self.start,
                    806,
                    69,
                    40,
                    30,
                    "Unknown",
                    canceled=8,
                    failed=43,
                    pipeline=run["id"],
                    revision="a" * 40,
                )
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
        self.assertEqual(query["filter"], 'pipeline.event.name == "pull_request"')
        self.assertEqual(query["include"], ["workflows.jobs"])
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
                    "Unknown",
                    pipeline=run["id"],
                    revision="a" * 40,
                )
            ],
        )

    def test_mixed_retries_use_first_success_and_have_no_comparable_scope(self):
        run = self.run_record(
            self.setup_workflow(), self.workflow(17, seconds=50), self.workflow(5)
        )
        with patch.object(
            ci_cost_circleci,
            "selection",
            side_effect=[Native("Full"), Native("Affected")],
        ):
            rows, _ = self.read({"data": [run]})
        self.assertEqual(
            rows,
            [
                Check(
                    self.start,
                    806,
                    23,
                    50,
                    30,
                    "Unknown",
                    pipeline=run["id"],
                    revision="a" * 40,
                )
            ],
        )

    def test_historical_labels_cannot_establish_control(self):
        run = self.run_record(self.setup_workflow(), self.workflow(17))
        with patch.object(
            ci_cost_circleci, "selection", return_value=Native("Affected")
        ):
            rows, calls = self.read({"data": [run]})
        self.assertIsNone(rows[0].control)
        self.assertEqual(len(calls), 2)

    def test_unmatched_or_retried_affected_check_has_no_savings_estimate(self):
        run = self.run_record(self.setup_workflow(), self.workflow(17))
        retry = self.run_record(
            self.setup_workflow(), self.workflow(17), self.workflow(2, status="failed")
        )
        with patch.object(
            ci_cost_circleci, "selection", return_value=Native("Affected")
        ):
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
            {"data": []},
            {"data": []},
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
                    "Unknown",
                    failed=43,
                    pipeline=run["id"],
                    revision="a" * 40,
                )
            ],
        )
        query = parse_qs(urlsplit(calls[3][0]).query)
        self.assertEqual(query["filter[run_id]"], [run["id"]])
        self.assertEqual(query["page[cursor]"], ["/t+"])
        self.assertEqual(
            parse_qs(urlsplit(calls[4][0]).query)["filter[workflow_id]"], [setup["id"]]
        )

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

    def test_web_failure_after_native_skip_and_retry_count_once(self):
        skipped = self.workflow(2, seconds=5)
        skipped["jobs"] = {
            "is_truncated": False,
            "total_count": 1,
            "items": [{"name": "Validation skipped"}],
        }
        first = self.workflow(100, name="Web CI", status="failed", seconds=20)
        second = self.workflow(80, name="Web CI", seconds=42)
        run = self.run_record(self.setup_workflow(), skipped, first)
        [check], _ = self.read({"data": [run]})
        self.assertIsNone(check.success)
        self.assertEqual(
            (check.selection, check.credits, check.failed), ("Skipped", 103, 100)
        )
        run = self.run_record(self.setup_workflow(), skipped, first, second)
        [check], _ = self.read({"data": [run]})
        self.assertEqual(
            (check.success, check.web_credits, check.credits), (42, 180, 183)
        )
        self.assertIsNone(check.web)
        self.assertIsNone(check.control)

    def test_web_retry_can_supersede_a_green_result_before_native_finishes(self):
        first = self.workflow(10, name="Web CI", seconds=12)
        retry = self.workflow(11, name="Web CI", status="canceled", seconds=20)
        retry["created_at"] = "2026-11-16T00:00:14Z"
        run = self.run_record(self.setup_workflow(), self.workflow(1), first, retry)
        [check], _ = self.read({"data": [run]})
        self.assertIsNone(check.success)
        self.assertEqual(check.canceled, 11)

    def test_duplicate_charge_does_not_disappear_from_lookup(self):
        setup = self.setup_workflow()
        self.prices.append(self.prices[0])
        with self.assertRaisesRegex(ValueError, "Duplicate"):
            self.read({"data": [self.run_record(setup)]})

    def modern(
        self,
        *,
        manual=False,
        native=17,
        web=10,
        tree="b" * 40,
        selection="Affected",
        rerun=False,
    ):
        def jobs(workflow, names):
            workflow["outcome"] = "succeeded"
            entries = [
                dict(
                    id=str(uuid4()),
                    name=name,
                    outcome="succeeded",
                    started_at=self.created,
                    ended_at=workflow["ended_at"],
                )
                for name in names
            ]
            workflow["jobs"] = dict(
                items=entries, total_count=len(entries), is_truncated=False
            )
            return [job["id"] for job in entries]

        setup, ios = self.setup_workflow(), self.workflow(native)
        [setup_job] = jobs(setup, ["select-workflows"])
        ids = jobs(ios, ci_cost_circleci.jobs_config()["circleci"]["jobs"])
        items = [setup, ios]
        worker, workflow = "", ""
        if web is not None:
            site = self.workflow(web, name="Web CI")
            [worker] = jobs(site, ["Web Checks & Tests"])
            workflow = site["id"]
            items.append(site)
        if rerun:
            items.append(self.workflow(5, status="canceled"))
        event = "api" if manual else "pull_request"
        run = self.run_record(*items, event=event)
        pr, base, revision = (
            ("", "", "a" * 40) if manual else ("806", "c" * 40, "a" * 40)
        )
        values = {
            "pipeline.id": run["id"],
            "pipeline.config.sha": revision,
            "pipeline.git.revision": revision,
            "pipeline.event.name": event,
            "pipeline.config.repository.name": "kyleve/Stuff",
            "pipeline.event.github.pull_request.base.sha": base,
            "pipeline.event.github.pull_request.head.sha": revision,
            "pipeline.event.github.pull_request.number": 806,
        }
        inventory = [
            "npm:stuff-flyover-site:test:browser:webkit",
            "npm:stuff-subway-mosaic:test:browser:webkit",
        ]
        plan = dict(
            version=1,
            repository="kyleve/Stuff",
            event=event,
            revision=revision,
            pr=pr,
            base=base,
            tree=tree,
            policy="selected",
            pipeline_id=run["id"],
            setup_job_id=setup_job,
            sites=["stuff-flyover-site", "stuff-subway-mosaic"]
            if web is not None
            else [],
            inventory=inventory,
            expected=inventory if web is not None else [],
            provider="circleci",
            environment="macOS",
            config=revision,
        )
        record = dict(
            version=1,
            provider="circleci",
            repository="kyleve/Stuff",
            pr=pr,
            base=base,
            head=revision,
            checkout=revision,
            run=run["id"],
            policy_revision=revision,
            examples=[],
        )
        full = selection == "Full"
        self.artifacts[setup_job] = {
            "web-assignment.json": plan,
            "setup-decision.json": dict(
                record,
                stage="setup",
                requested_scope="full" if full else "candidate",
                reason="global_input" if full else "native",
                attempt=setup["id"],
                job=setup_job,
            ),
        }
        self.artifacts[ids[0]] = {
            "builder-decision.json": dict(
                record,
                stage="builder",
                requested_scope="full" if full else "affected",
                reason="setup_full" if full else "affected",
                attempt=ios["id"],
                job=ids[0],
            ),
        }
        self.artifacts[ids[-1]] = {
            "coverage.json": dict(
                event=dict(
                    version=3,
                    provider="circleci",
                    repository="kyleve/Stuff",
                    pr=pr,
                    base=base,
                    head=revision,
                    pr_head="" if manual else revision,
                    pipeline=run["id"],
                    workflow=ios["id"],
                    event=event,
                    xcode="27.2",
                    runtime="27.2",
                    tree="b" * 40,
                    policy="production",
                    setup={
                        "job": setup_job,
                        "result": "control" if manual else "checked",
                    },
                    scope="full" if full else "candidate",
                ),
                jobs=dict(zip(("builder", "units", "snapshots", "verifier"), ids)),
                inventory=dict(units=2, snapshots=1, snapshot_suites=1),
                coverage={
                    "units-0": dict(full=2, actual=2 if full else 1, cases=5),
                    "snapshots-0": dict(full=1, actual=int(full), cases=int(full)),
                    "snapshots-1": dict(full=0, actual=0, cases=0),
                },
                units=["A", "B"] if full else ["B"],
                snapshots=["C"] if full else [],
                snapshot_suites=["C/D"] if full else [],
                selection="d" * 64,
                audit_violation=False if full else None,
                violation=False,
                requested="full" if full else "affected",
                fallback="Full validation requested by setup" if full else "",
            )
        }
        proof = dict(plan, job_id=worker, workflow_id=workflow, verified=True)
        if worker:
            self.artifacts[worker] = {"web.json": dict(proof, executed=inventory)}
        if not manual:
            self.proofs.append(dict(proof, run="5", attempt="1"))
        return run, values

    def test_no_work_is_not_an_affected_selection(self):
        run, values = self.modern(web=None)
        report = next(
            data["coverage.json"]
            for data in self.artifacts.values()
            if "coverage.json" in data
        )
        report["units"] = []
        report["coverage"]["units-0"].update(actual=0, cases=0)
        [check], _ = self.read({"data": [run]}, values, {"data": []})
        self.assertIsNone(check.native)
        self.assertEqual(check.credits, 18)

    def test_missing_native_jobs_leave_builder_evidence_incomplete(self):
        run, values = self.modern(selection="Full")
        run["attributes"]["workflows"]["items"][1].pop("jobs")
        [check], _ = self.read({"data": [run]}, values, {"data": []})
        self.assertFalse(check.complete)
        self.assertIsNone(check.native)
        self.assertEqual(check.credits, 28)

    def test_verifier_totals_must_match_the_actual_worker_reports(self):
        run, values = self.modern(web=None)
        report = next(
            data["coverage.json"]
            for data in self.artifacts.values()
            if "coverage.json" in data
        )
        for field, update in (
            ("inventory", {"units": 2000}),
            ("coverage", {"snapshots-0": dict(full=1, actual=1, cases=1)}),
            ("coverage", {"units-0": dict(full=2, actual=1, cases=0)}),
            ("coverage", {"snapshots-1": dict(full=0, actual=0, cases=1)}),
        ):
            with self.subTest(update=update), patch.dict(report[field], update):
                [check], _ = self.read({"data": [run]}, values, {"data": []})
                self.assertIsNone(check.native)
                self.assertEqual(check.credits, 18)

    def test_missing_or_stale_empty_setup_cannot_hide_required_web_work(self):
        run, values = self.modern(selection="Full")
        workflows = run["attributes"]["workflows"]
        workflows["items"].pop()
        workflows["total_count"] = 2
        records = next(
            data for data in self.artifacts.values() if "web-assignment.json" in data
        )
        assignment = records["web-assignment.json"]
        for changes in (
            {},
            {"web-assignment.json": {}},
            {"web-assignment.json": dict(assignment, expected=[])},
            {
                "web-assignment.json": dict(
                    assignment, expected=[], sites=[], revision="c" * 40
                )
            },
        ):
            entries = {k: v for k, v in records.items() if k != "web-assignment.json"}
            with (
                self.subTest(changes=changes),
                patch.dict(records, {**entries, **changes}, clear=True),
            ):
                [check], _ = self.read({"data": [run]}, values)
                self.assertIsNone(check.success)
                self.assertIsNone(check.native)
                self.assertEqual(check.credits, 18)

    def test_empty_web_assignment_needs_verification_even_after_native_retry(self):
        run, values = self.modern(web=None, rerun=True)
        [retry], _ = self.read({"data": [run]}, values)
        self.assertIsNotNone(retry.success)
        self.assertIsNone(retry.web)
        self.proofs.clear()
        [unknown], _ = self.read({"data": [run]}, values)
        self.assertIsNone(unknown.success)
        self.assertEqual(unknown.credits, retry.credits)

    def test_only_clean_full_controls_at_same_revision_contribute_to_median(self):
        run, values = self.modern(web=None)
        controls = [
            self.modern(manual=True, native=native, selection="Full", **options)
            for native, options in [
                (30, {}),
                (50, {}),
                (200, {}),
                (400, {"tree": "f" * 40}),
                (500, {"web": None}),
                (600, {"rerun": True}),
            ]
        ]
        [check], calls = self.read(
            {"data": [run]},
            values,
            {"data": [item for item, _ in controls]},
            *[values for _, values in controls],
        )
        self.assertEqual(check.selection, "Affected")
        self.assertEqual(check.control, 61)
        self.assertEqual(check.web.assignment["sites"], [])
        self.assertEqual(check.native.coverage["snapshot_suites"], [])
        self.assertEqual(
            json.loads(calls[3][2])["filter"],
            'pipeline.event.name == "api" and pipeline.parameters.manual_full_gate == "true"',
        )
        self.proofs[0]["tree"] = "0" * 40
        [stale], _ = self.read({"data": [run]}, values)
        self.assertIsNone(stale.control)
        self.assertIsNone(stale.web)

    def test_global_full_does_not_count_a_diagnostic_echo_as_a_failure(self):
        run, values = self.modern(selection="Full")
        [check], _ = self.read({"data": [run]}, values)
        self.assertTrue(check.complete)
        self.assertEqual(
            [d.reason for d in check.decisions], ["global_input", "setup_full"]
        )
        self.assertFalse(any(d.fallback for d in check.decisions))
        self.assertEqual(check.selection, "Full")
        self.assertTrue(check.native.coverage["fallback"])
        self.assertEqual(len(check.web.browsers), 2)
        self.assertEqual(check.web.seconds, 30)
        records = next(
            data for data in self.artifacts.values() if "builder-decision.json" in data
        )
        records["builder-decision.json"]["attempt"] = str(uuid4())
        [partial], _ = self.read({"data": [run]}, values)
        self.assertFalse(partial.complete)
        self.assertEqual(partial.native, check.native)

    def test_failed_setup_has_a_diagnostic_without_any_worker(self):
        run, values = self.modern()
        run["attributes"]["workflows"]["items"] = run["attributes"]["workflows"][
            "items"
        ][:1]
        run["attributes"]["workflows"]["total_count"] = 1
        day, name, amount, _, key = self.prices[0]
        self.prices[0] = (day, name, amount, "failed", key)
        records = next(
            data for data in self.artifacts.values() if "setup-decision.json" in data
        )
        records["setup-decision.json"].update(
            stage="continuation", reason="invalid_policy", requested_scope="full"
        )
        [check], _ = self.read({"data": [run]}, values)
        self.assertTrue(check.decisions[0].fallback)
        self.assertEqual(check.failed, amount)
        self.assertIsNone(check.native)
        self.assertIsNone(check.success)

    def test_unverified_web_results_are_excluded_but_charged(self):
        run, values = self.modern(selection="Full")
        data = next(
            data["web.json"] for data in self.artifacts.values() if "web.json" in data
        )
        for changes in (
            {"verified": False},
            {"job_id": str(uuid4())},
            {"executed": []},
            {"executed": data["executed"] * 2},
            {"tree": "0" * 40},
            {"policy": "stale"},
            {"config": "9" * 40},
            {"environment": "Linux"},
        ):
            with self.subTest(changes=changes), patch.dict(data, changes):
                [check], _ = self.read({"data": [run]}, values)
                self.assertIsNone(check.web)
                self.assertEqual(check.web_credits, 10)

    def test_repeated_job_ids_are_cached_but_cannot_establish_avoidance(self):
        run, values = self.modern(selection="Full")
        items = run["attributes"]["workflows"]["items"]
        retry = self.workflow(10, status="failed")
        retry["jobs"] = items[1]["jobs"]
        items.append(retry)
        run["attributes"]["workflows"]["total_count"] = len(items)
        [check], _ = self.read({"data": [run]}, values)
        self.assertIsNone(check.native)
        self.assertIsNone(check.web)
        self.assertEqual(check.failed, 10)
        calls = [call.args for call in self.fetch.call_args_list]
        self.assertEqual(len(calls), len(set(calls)))
        self.assertFalse(check.complete)

    def test_decision_disagreement_drops_only_the_attribution(self):
        run, values = self.modern(selection="Full")
        record = next(
            data["setup-decision.json"]
            for data in self.artifacts.values()
            if "setup-decision.json" in data
        )
        record.update(requested_scope="candidate", reason="unsafe_mode")
        [check], _ = self.read({"data": [run]}, values)
        self.assertIsNotNone(check.native)
        self.assertFalse(check.complete)
        self.assertEqual([d.reason for d in check.decisions], ["setup_full"])

    def test_unknown_identity_rejects_both_diagnostics_and_coverage(self):
        run, values = self.modern(selection="Full")
        for field in (
            "pipeline.id",
            "pipeline.git.revision",
            "pipeline.config.sha",
            "pipeline.event.github.pull_request.head.sha",
            "pipeline.event.github.pull_request.base.sha",
        ):
            with self.subTest(field=field):
                [check], _ = self.read(
                    {"data": [run]}, dict(values, **{field: "0" * 40})
                )
                self.assertIsNone(check.native)
                self.assertIsNone(check.web)
                self.assertFalse(check.decisions)
                self.assertEqual(check.credits, 28)

    def test_missing_declared_web_job_does_not_establish_success(self):
        run, values = self.modern(selection="Full")
        run["attributes"]["workflows"]["items"].pop()
        run["attributes"]["workflows"]["total_count"] = 2
        [check], _ = self.read({"data": [run]}, values)
        self.assertIsNone(check.success)
        self.assertIsNone(check.web)
        self.assertIsNone(check.native)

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
