"""A continuation cannot replace the original selection or its pinned inputs."""

from io import BytesIO
import json
import unittest
from unittest.mock import patch
from urllib.error import HTTPError
from uuid import uuid4

from Tools.CI import (
    ios,
    ios_handoff,
    ios_plan,
    ios_provider,
    ios_request,
    main_validation,
    validation,
)


def key():
    return str(uuid4())


class MainValidationTests(unittest.TestCase):
    def setUp(self):
        self.revision, workflow, pipeline = "b" * 40, key(), key()
        self.check = {
            "id": 101,
            "name": "Full main validation - 5f599fdc",
            "app": {"id": 18001},
            "head_sha": self.revision,
            "conclusion": "success",
            "status": "completed",
            "started_at": "2026-01-01T01:00:00Z",
            "external_id": json.dumps({"workflow-id": workflow}),
            "details_url": f"https://app.circleci.com/workflow/{workflow}?tracking",
        }
        self.values = {
            "pipeline.id": pipeline,
            "pipeline.project.slug": ios_provider.PROJECT,
            "pipeline.event.name": "push",
            "pipeline.event.github.ref": "refs/heads/main",
            "pipeline.event.github.after": self.revision,
            "pipeline.trigger.received_at": "2026-01-01T01:00:04Z",
            "pipeline.git.revision": self.revision,
            "pipeline.git.branch": "main",
            "pipeline.git.repo_url": "https://github.com/kyleve/Stuff",
            "pipeline.config.repository.name": "kyleve/Stuff",
            "pipeline.config.file_path": ".circleci/config.yml",
            "pipeline.config.ref": "refs/heads/main",
            "pipeline.config.sha": self.revision,
            "pipeline.trigger_parameters.github_app.forced": "false",
        }
        owner = {
            "pipeline_id": pipeline,
            "status": "success",
            "project_slug": ios_provider.PROJECT,
        }
        self.workflows = [
            dict(owner, id=key(), name="Plan iOS"),
            dict(owner, id=workflow, name="Full main validation"),
        ]
        self.jobs = [
            dict(name=f"{role} (push)", job_number=index, id=key(), status="success")
            for index, role in enumerate(sorted(validation.JOBS), 1)
        ]
        api = ios_provider.API
        self.records = {
            f"{api}/workflow/{workflow}": self.workflows[1],
            f"{api}/pipeline/{pipeline}/values": self.values,
            f"{api}/pipeline/{pipeline}/workflow": {"items": self.workflows},
            f"{api}/workflow/{workflow}/job": {"items": self.jobs},
        }

    def test_push_pins_the_whole_update_even_if_main_has_advanced(self):
        before, newer = "a" * 40, "c" * 40
        update = dict(
            activity_type="pr_merge",
            timestamp="2026-01-01T01:00:00Z",
            ref="refs/heads/main",
            before=before,
            after=self.revision,
        )
        rows = [dict(update, before=self.revision, after=newer), update]
        self.records[
            "https://api.github.com/repos/kyleve/Stuff/activity?ref=refs%2Fheads%2Fmain&per_page=100"
        ] = rows

        def previous():
            return main_validation.previous_tip(
                self.values["pipeline.id"], self.revision, self.records.__getitem__
            )

        self.assertEqual(previous(), before)
        update["activity_type"] = "push"
        self.assertEqual(previous(), before)
        for obj, field, value in (
            (self.values, "pipeline.trigger_parameters.github_app.forced", "true"),
            (self.values, "pipeline.event.name", "schedule"),
            (self.values, "pipeline.event.github.after", newer),
            (update, "timestamp", "2026-01-01T00:50:00Z"),
            (rows[0], "activity_type", "force_push"),
            (rows[0], "before", before),
            (update, "activity_type", "force_push"),
            (update, "before", "0" * 40),
            (update, "ref", "refs/heads/other"),
            (update, "after", newer),
        ):
            with (
                self.subTest(field=field),
                patch.dict(obj, {field: value}),
                self.assertRaises(ValueError),
            ):
                previous()
        rows.append(dict(update, before=newer))
        with self.assertRaises(ValueError):
            previous()

    def covered_by(self):
        def read(url):
            if url.startswith(
                f"https://api.github.com/repos/kyleve/Stuff/commits/{self.revision}/check-runs?"
            ):
                return {"check_runs": [self.check], "total_count": 1}
            return self.records[url]

        return main_validation.covered_by(self.revision, read)

    def test_selected_pushes_require_the_selected_workflow(self):
        setup, current = self.workflows

        def lookup(mode):
            return ios_provider.workflows(
                current["pipeline_id"],
                "push",
                current["id"],
                self.records.__getitem__,
                mode=mode,
            )

        for mode in ("focused", "empty"):
            with self.assertRaises(ValueError):
                lookup(mode)
            with patch.dict(current, name="Selected main validation"):
                self.assertEqual(lookup(mode), (setup, current))

    def test_only_full_success_at_the_exact_commit_can_cover_a_day(self):
        self.assertEqual(self.covered_by(), self.workflows[1]["id"])
        for obj, field, value in (
            (self.check, "app", {"id": 1}),
            (self.check, "conclusion", "failure"),
            (self.check, "details_url", None),
            (self.check, "name", "Selected main validation - 5f599fdc"),
            (self.values, "pipeline.event.name", "api"),
            (self.values, "pipeline.config.sha", "d" * 40),
            (self.values, "pipeline.git.branch", "feature"),
            (self.workflows[1], "name", "Selected main validation"),
            (self.workflows[1], "project_slug", "other"),
            (self.workflows[0], "status", "running"),
            (self.workflows[0], "id", self.workflows[1]["id"]),
            (self.jobs[0], "status", "canceled"),
        ):
            with (
                self.subTest(field=field),
                patch.dict(obj, {field: value}),
                self.assertRaises(ValueError),
            ):
                self.covered_by()
        self.values["pipeline.git.revision"] = self.values["pipeline.config.sha"] = (
            "e" * 40
        )
        with self.assertRaisesRegex(ValueError, "different revision"):
            self.covered_by()

    def test_a_daily_result_is_independent_of_the_audience_builds(self):
        self.values["pipeline.event.name"] = "schedule"
        del self.values["pipeline.trigger_parameters.github_app.forced"]
        self.workflows[0]["name"] = "Prepare workflow"
        sibling = dict(
            self.workflows[0], id=key(), name="Daily Where Audiences", status="failed"
        )
        self.workflows.append(sibling)
        for job in self.jobs:
            job["name"] = job["name"].replace("(push)", "(schedule)")
        self.assertEqual(self.covered_by(), self.workflows[1]["id"])
        self.workflows.append(dict(sibling, id=key(), status="success"))
        self.assertEqual(self.covered_by(), self.workflows[1]["id"])
        with (
            patch.dict(sibling, name="Other"),
            self.assertRaisesRegex(ValueError, "ambiguous"),
        ):
            self.covered_by()
        self.jobs.pop()
        with self.assertRaisesRegex(ValueError, "Missing CircleCI jobs"):
            self.covered_by()

    def test_partial_history_cannot_hide_a_newer_failure(self):
        rows = [{"name": "other", "id": i} for i in range(100)]
        rows[0] = dict(self.check, id=0, started_at="2026-01-01T00:00:00Z")
        first = dict(total_count=101, check_runs=rows)
        last = dict(total_count=101, check_runs=[self.check])

        def lookup(*pages):
            responses = iter(pages)
            return ios_provider.main_check(self.revision, lambda _: next(responses))

        self.assertEqual(lookup(first, last), self.workflows[1]["id"])
        for pages in (
            (first, dict(last, check_runs=[dict(self.check, conclusion="failure")])),
            (
                first,
                dict(
                    last,
                    check_runs=[dict(self.check, started_at=rows[0]["started_at"])],
                ),
            ),
            (dict(first, check_runs=[]), last),
            (first, dict(last, total_count=102, check_runs=[self.check, rows[0]])),
            (first, dict(last, check_runs=[dict(self.check, id=0)])),
        ):
            with self.assertRaises(ValueError):
                lookup(*pages)

    def test_ambiguous_attempts_never_qualify(self):
        self.workflows.append(dict(self.workflows[1], id=key()))
        with self.assertRaisesRegex(ValueError, "one setup"):
            self.covered_by()

    def test_manifest_changes_require_full_before_any_project_code_runs(self):
        with (
            patch.object(
                ios,
                "files_at",
                side_effect=[{}, {"Apps/Project.swift": "100644 blob new"}],
            ),
            patch.object(ios_plan, "prepare") as prepare,
        ):
            work = ios_plan.plan({"base": "base", "merge": "merge"})
            self.assertEqual(work["mode"], "full")
            prepare.assert_not_called()


class HandoffTests(unittest.TestCase):
    def setUp(self):
        self.setup, self.running = key(), key()
        self.job = {"name": "route", "id": key(), "job_number": 3, "status": "success"}
        self.request = dict(
            version=1,
            pipeline=key(),
            setupWorkflow=self.setup,
            setupJob=self.job["id"],
            event="pull_request",
            pr=3,
            base="base",
            head="head",
            merge="merge",
            config="head",
            work={"mode": "empty"},
        )
        self.env = dict(
            VALIDATION_EVENT="pull_request",
            IOS_MODE="empty",
            CI_PR_NUMBER="3",
            CI_HEAD_SHA="head",
            CI_BASE_REF="main",
            VALIDATION_CONFIG_SHA="head",
            CI_CHECKOUT_SHA="head",
            CI_PIPELINE=self.request["pipeline"],
            IOS_SETUP=self.setup,
            IOS_MERGE="merge",
            IOS_LAYOUT="none",
            IOS_EXECUTOR="m4-pro-large",
            IOS_REQUEST_DIGEST=ios_request.digest(self.request),
            CIRCLE_WORKFLOW_ID=self.running,
        )

    def test_discovery_waits_for_visibility_but_never_accepts_a_replacement(self):
        source = dict(status="success", id=self.setup)
        active = dict(status="running", id=self.running)
        attempts = [(None, active), (dict(source, status="running"), active)] + [
            (source, active)
        ] * 5
        with (
            patch.object(ios_handoff.time, "sleep"),
            patch.object(ios_provider, "workflows", side_effect=attempts),
            patch.object(
                validation,
                "jobs",
                side_effect=[
                    [],
                    [dict(self.job, status="running")],
                    [self.job],
                    [self.job],
                    [self.job],
                ],
            ),
            patch.object(
                ios_provider,
                "artifacts",
                side_effect=[
                    HTTPError(None, 404, "", {}, BytesIO()),
                    [],
                    [self.request, {"layout": "none"}],
                ],
            ),
            patch.object(
                ios_request, "git", side_effect=["merge", "base", "base head"]
            ),
        ):
            self.assertEqual(
                ios_handoff.load(ios_request.ROOT, self.env), (self.request, self.job)
            )
        with (
            patch.object(
                ios_provider, "workflows", return_value=(dict(source, id=key()), active)
            ),
            self.assertRaisesRegex(ValueError, "setup"),
        ):
            ios_handoff.load(ios_request.ROOT, self.env)

    def test_changed_scope_and_recomputed_digest_disagree_with_uploaded_original(self):
        rewritten = dict(
            self.request, work={"mode": "focused", "units": ["Tests/Fruit"]}
        )
        for edit in (
            dict(IOS_REQUEST_DIGEST=ios_request.digest(rewritten)),
            dict(CI_HEAD_SHA="other"),
            dict(IOS_MODE="full"),
            dict(IOS_LAYOUT="serial", IOS_EXECUTOR="m4-pro-medium"),
            dict(IOS_SETUP=key()),
        ):
            with (
                self.subTest(edit=edit),
                patch.object(
                    ios_request, "git", side_effect=["merge", "base", "base head"]
                ),
                self.assertRaises(ValueError),
            ):
                ios_handoff.validate(
                    ios_request.ROOT,
                    dict(self.env, **edit),
                    self.request,
                    {"layout": "none"},
                    self.job,
                )

    def test_push_reductions_need_ancestry_but_no_daily_or_manual_run_can_narrow(self):
        before, after = "b" * 40, "c" * 40

        def validate(event, base, mode, ancestor=before):
            request = dict(
                self.request,
                event=event,
                pr=0,
                base=base,
                head=after,
                merge=after,
                config=after,
                work={"mode": mode},
            )
            layout = "none" if mode == "empty" else "sharded"
            env = dict(
                self.env,
                VALIDATION_EVENT=event,
                IOS_MODE=mode,
                IOS_LAYOUT=layout,
                CI_BRANCH="main",
                CI_CHECKOUT_SHA=after,
                VALIDATION_CONFIG_SHA=after,
                IOS_MERGE=after,
                IOS_REQUEST_DIGEST=ios_request.digest(request),
            )
            with patch.object(ios_request, "git", side_effect=[after, ancestor]):
                ios_handoff.validate(
                    ios_request.ROOT, env, request, {"layout": layout}, self.job
                )

        validate("push", before, "empty")
        validate("push", before, "focused")
        validate("push", None, "full")
        with self.assertRaisesRegex(ValueError, "previous"):
            validate("push", before, "focused", ancestor="d" * 40)
        with self.assertRaisesRegex(ValueError, "previous"):
            validate("push", None, "empty")
        for event in ("api", "schedule"):
            validate(event, None, "full")
            with self.assertRaisesRegex(ValueError, "in full"):
                validate(event, None, "focused")

    def test_a_handoff_needs_the_same_parents_and_merge(self):
        current = (
            "base refs/heads/main\nhead refs/pull/3/head\nmerge refs/pull/3/merge\n"
        )
        with patch.object(ios_request, "git", return_value=current):
            ios_request.recheck_refs(ios_request.ROOT, self.request)
        for value in ("base", "head", "merge"):
            with (
                patch.object(
                    ios_request,
                    "git",
                    return_value=current.replace(value + " ", "new "),
                ),
                self.assertRaisesRegex(ValueError, "moved"),
            ):
                ios_request.recheck_refs(ios_request.ROOT, self.request)
