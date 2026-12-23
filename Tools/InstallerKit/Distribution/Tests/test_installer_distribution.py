from contextlib import redirect_stderr, redirect_stdout
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, patch

from Tools.InstallerKit.Registry.Sources.installer_apps import load_app
from Tools.Tests.Fixtures.installer_source_fixtures import source_trees
from Tools.InstallerKit.Distribution.Sources.installer_distribution import (
    Publication,
    Retirement,
    finish as finish_distribution,
    is_current,
    main,
    select_plan,
    validate_ipa,
)
from Tools.Tests.Fixtures.where_distribution_fixtures import SHA
from Tools.InstallerKit.Distribution.Tests.Fixtures.archives import write_ipa


APP = load_app("where")
REPO = "fixture/Stuff"
FEED_URL = "https://fixture.github.io/Stuff/updates.json"
IPA_URL = "https://github.com/fixture/Stuff/releases/download/installer-where-pr-42-2-1/app.ipa"


def where_checkout(pr):
    trees = source_trees(pr["head"]["sha"], APP.source_directory)
    return lambda path: trees[path.rsplit("/", 1)[1]] if "/git/trees/" in path else pr


def finish(plan, repository, ipa, fetch, service):
    return finish_distribution(
        plan, repository, ipa, fetch, service, {"run": 2, "attempt": 1}, FEED_URL, APP
    )


def pr_event(
    action="synchronize", labeled=True, state="open", fork=False, mergeable=True
):
    return {
        "repository": {"full_name": REPO},
        "number": 42,
        "action": action,
        "label": {"name": "installable"},
        "pull_request": {
            "number": 42,
            "state": state,
            "mergeable": mergeable,
            "labels": [{"name": "installable"}] if labeled else [],
            "head": {
                "sha": SHA,
                "repo": {"full_name": "other/Stuff" if fork else REPO},
            },
            "base": {"ref": "stack-parent", "repo": {"full_name": REPO}},
        },
    }


def plan(event):
    return select_plan("pull_request_target", event, REPO, "refs/heads/main", "b" * 40)


def labeled(*names):
    event = pr_event()
    event["pull_request"]["labels"] = [{"name": name} for name in names]
    return event


class ScopedInstallationTests(unittest.TestCase):
    def run_plan(
        self,
        event,
        live=None,
        *,
        enabled=("where", "throw"),
        conflict=False,
        manual=False,
    ):
        from Tools.InstallerKit.Distribution.Sources.installer_update_feed import (
            GitHubUpdateFeed,
        )

        pr = dict((live or event)["pull_request"], mergeable=not conflict)
        trees = source_trees(
            SHA, APP.source_directory, "Throw", load_app("mrreview").source_directory
        )

        def fetch(path):
            if path == f"repos/{REPO}/pulls/42":
                return pr
            prefix = f"repos/{REPO}/git/trees/"
            self.assertTrue(path.startswith(prefix))
            return trees[path[len(prefix) :]]

        catalog = {
            "apps": [
                {"id": "where", "channels": [{"name": "pr-42", "active": True}]},
                {
                    "id": "throw",
                    "channels": [{"name": "pr-42", "active": False, "buildStatus": {}}],
                },
            ]
        }
        variables = {f"{app.upper()}_DISTRIBUTION_ENABLED": "true" for app in enabled}
        with (
            tempfile.TemporaryDirectory() as tmp,
            patch.dict(
                os.environ,
                GH_TOKEN="fixture",
                INSTALLER_VARIABLES=json.dumps(variables),
                GITHUB_RUN_ATTEMPT="1",
            ),
            patch.object(GitHubUpdateFeed, "load_for_deployment", return_value=catalog),
            patch(
                "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch",
                side_effect=fetch,
            ) as api,
            redirect_stdout(io.StringIO()) as stdout,
            redirect_stderr(io.StringIO()) as stderr,
        ):
            path = Path(tmp) / "event"
            output = Path(tmp) / "output"
            if manual:
                event = {
                    "repository": event["repository"],
                    "inputs": {"pull_request": "42"},
                }
            path.write_text(json.dumps(event))
            result = main(
                [
                    "plan",
                    "--event",
                    str(path),
                    "--event-name",
                    "workflow_dispatch" if manual else "pull_request_target",
                    "--repository",
                    REPO,
                    "--ref",
                    "refs/heads/main",
                    "--sha",
                    "b" * 40,
                    "--output",
                    str(output),
                ]
            )
            self.assertEqual(result, int(conflict), stderr.getvalue())
            if conflict:
                self.assertIn("merge conflicts", stderr.getvalue())
            self.assertEqual(output.read_text(), stdout.getvalue())
            self.tree_reads = sum(
                "/git/trees/" in call.args[0] for call in api.call_args_list
            )
            return dict(line.split("=", 1) for line in output.read_text().splitlines())

    def test_matrix_combines_exact_grants_and_batches_only_withdrawn_channels(self):
        for names, apps, retire in (
            (["installable:where"], ["where"], True),
            (["installable:throw"], ["throw"], True),
            (["installable:where", "installable:throw"], ["where", "throw"], False),
            (["installable", "installable:where"], ["where", "throw"], False),
            (
                [
                    "installable:where-dev",
                    "installable:WHERE",
                    "installable:",
                    "installable:throw ",
                ],
                [],
                True,
            ),
        ):
            with self.subTest(names=names):
                outputs = self.run_plan(labeled(*names))
                self.assertEqual(json.loads(outputs["apps"]), apps)
                self.assertEqual(outputs.get("retire"), "true" if retire else None)
                # Both apps use the same cached root tree.
                self.assertEqual(
                    self.tree_reads, 4 if "where" in apps else int("throw" in apps)
                )
                self.assertEqual(outputs["sha"], SHA if apps else "")

    def test_request_mr_review_alone_even_when_all_registered_apps_are_available(self):
        outputs = self.run_plan(
            labeled("installable:mrreview"), enabled=("mrreview", "where", "throw")
        )
        self.assertEqual(outputs["apps"], '["mrreview"]')
        self.assertEqual(outputs["retire"], "true")

    def test_event_and_live_requests_must_both_authorize_the_app(self):
        where, throw = labeled("installable:where"), labeled("installable:throw")
        for event, live, expected in (
            (where, throw, []),
            (where, pr_event(), ["where"]),
            (pr_event(), throw, ["throw"]),
        ):
            outputs = self.run_plan(event, live)
            self.assertEqual(json.loads(outputs["apps"]), expected)
        manual = self.run_plan(throw, manual=True)
        self.assertEqual(json.loads(manual["apps"]), ["throw"])
        self.assertEqual(manual["retire"], "true")

    def test_withdrawal_survives_a_conflict_or_empty_matrix(self):
        where = labeled("installable:where")
        self.assertEqual(self.run_plan(where, conflict=True), {"retire": "true"})
        disabled = self.run_plan(where, enabled=("throw",))
        self.assertEqual(disabled["apps"], "[]")
        self.assertEqual(disabled["retire"], "true")
        self.assertEqual(self.tree_reads, 0)

    def test_another_pr_at_the_same_head_cannot_authorize_a_build_or_retirement(self):
        wrong_pr = {**labeled("installable:where")["pull_request"], "number": 43}
        for event_plan in (Publication(SHA, 42), Retirement(42)):
            with (
                self.subTest(plan=event_plan),
                self.assertRaisesRegex(ValueError, "number"),
            ):
                is_current(event_plan, REPO, lambda _: wrong_pr, "where")

    def test_bad_api_data_never_means_every_label_was_removed(self):
        for labels in (None, [None], [{}], [{"name": 1}], [{"name": ""}]):
            with self.subTest(labels=labels), self.assertRaises(ValueError):
                event = pr_event()
                event["pull_request"]["labels"] = labels
                plan(event)

    def test_mergeability_wait_and_completed_archive_cannot_borrow_a_sibling_label(
        self,
    ):
        where, throw = labeled("installable:where"), labeled("installable:throw")
        fetch = Mock(
            side_effect=[
                pr_event(mergeable=None)["pull_request"],
                throw["pull_request"],
            ]
        )
        with patch(
            "Tools.InstallerKit.Distribution.Sources.installer_distribution.time.sleep"
        ):
            self.assertFalse(is_current(plan(where), REPO, fetch, "where"))
        with tempfile.TemporaryDirectory() as tmp:
            ipa = Path(tmp) / "Where.ipa"
            write_ipa(ipa)
            service = Mock()
            result = finish(
                plan(where), REPO, ipa, lambda _: throw["pull_request"], service
            )
            self.assertIsNone(result.receipt)
            service.publish.assert_not_called()


class InstallerDistributionTests(unittest.TestCase):
    def test_main_and_manual_main_publish_only_exact_branch_revision(self):
        event = {"repository": {"full_name": REPO}, "after": SHA}
        for kind in ("push", "workflow_dispatch"):
            self.assertEqual(
                select_plan(kind, event, REPO, "refs/heads/main", SHA),
                Publication(SHA, None),
            )
            self.assertIsNone(select_plan(kind, event, REPO, "refs/heads/feature", SHA))
        self.assertIsNone(
            select_plan(
                "push", {**event, "deleted": True}, REPO, "refs/heads/main", SHA
            )
        )

    def test_opted_in_prs_use_head_not_controller_sha_including_stacked_prs(self):
        for action in ("opened", "reopened", "synchronize", "labeled"):
            with self.subTest(action=action):
                self.assertEqual(plan(pr_event(action)), Publication(SHA, 42))
        for event in (pr_event(fork=True), pr_event("edited")):
            self.assertIsNone(plan(event))
        self.assertIsNone(
            select_plan(
                "pull_request", pr_event(), REPO, "refs/pull/42/merge", "b" * 40
            )
        )

    def test_unrelated_label_event_preserves_displaced_pending_channel_update(self):
        event = pr_event("labeled")
        event["label"]["name"] = "unrelated"
        self.assertEqual(plan(event), Publication(SHA, 42))
        event["pull_request"]["labels"] = [{"name": "unrelated"}]
        self.assertEqual(plan(event), Retirement(42))

    def test_label_removal_and_close_retire_pages(self):
        self.assertEqual(plan(pr_event("unlabeled", labeled=False)), Retirement(42))
        self.assertEqual(plan(pr_event("closed", state="closed")), Retirement(42))
        self.assertEqual(plan(pr_event(labeled=False)), Retirement(42))

    def test_late_publish_and_retirement_are_rechecked_against_live_state(self):
        publication = Publication(SHA, 42)
        current = pr_event()["pull_request"]
        self.assertTrue(is_current(publication, REPO, lambda _: current, APP.id))
        for live in (
            pr_event(labeled=False)["pull_request"],
            pr_event(state="closed")["pull_request"],
            {**current, "head": {**current["head"], "sha": "c" * 40}},
        ):
            self.assertFalse(is_current(publication, REPO, lambda _: live, APP.id))
        self.assertFalse(is_current(Retirement(42), REPO, lambda _: current, APP.id))
        self.assertFalse(
            is_current(
                Publication(SHA, None),
                REPO,
                lambda _: {"object": {"sha": "c" * 40}},
                APP.id,
            )
        )

    def test_pending_mergeability_resolves_without_requiring_other_checks_to_pass(self):
        pending = pr_event(mergeable=None)["pull_request"]
        ready = {**pr_event()["pull_request"], "mergeable_state": "blocked"}
        fetch = Mock(side_effect=[pending, ready])
        with patch(
            "Tools.InstallerKit.Distribution.Sources.installer_distribution.time.sleep"
        ) as sleep:
            self.assertTrue(is_current(Publication(SHA, 42), REPO, fetch, APP.id))
        self.assertEqual(fetch.call_count, 2)
        sleep.assert_called_once()

    def test_mergeability_wait_rechecks_changed_head_label_state_and_repository(self):
        current = pr_event()["pull_request"]
        pending = {**current, "mergeable": None}
        for live in (
            pr_event(labeled=False)["pull_request"],
            pr_event(state="closed")["pull_request"],
            pr_event(fork=True)["pull_request"],
            {**current, "head": {**current["head"], "sha": "c" * 40}},
        ):
            with (
                self.subTest(live=live),
                patch(
                    "Tools.InstallerKit.Distribution.Sources.installer_distribution.time.sleep"
                ),
            ):
                fetch = Mock(side_effect=[pending, live])
                self.assertFalse(is_current(Publication(SHA, 42), REPO, fetch, APP.id))
                self.assertEqual(fetch.call_count, 2)

    def test_pending_mergeability_can_resolve_to_a_conflict(self):
        fetch = Mock(
            side_effect=[
                pr_event(mergeable=None)["pull_request"],
                pr_event(mergeable=False)["pull_request"],
            ]
        )
        with (
            patch(
                "Tools.InstallerKit.Distribution.Sources.installer_distribution.time.sleep"
            ),
            self.assertRaisesRegex(ValueError, "has merge conflicts"),
        ):
            is_current(Publication(SHA, 42), REPO, fetch, APP.id)

    def test_retirement_ignores_conflicts_and_pending_mergeability(self):
        for mergeable in (False, None):
            for event in (
                pr_event("unlabeled", labeled=False, mergeable=mergeable),
                pr_event("closed", state="closed", mergeable=mergeable),
            ):
                with (
                    self.subTest(event=event),
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_distribution.time.sleep"
                    ) as sleep,
                ):
                    service = Mock()
                    self.assertIn(
                        "retirement",
                        finish(
                            plan(event),
                            REPO,
                            None,
                            lambda _: event["pull_request"],
                            service,
                        ).summary,
                    )
                    self.assertEqual(service.method_calls, [])
                    service.publish.assert_not_called()
                    sleep.assert_not_called()

    def test_publishing_requires_clean_optimized_development_identity_and_matching_commit(
        self,
    ):
        with tempfile.TemporaryDirectory() as temporary:
            ipa = Path(temporary) / "Where.ipa"
            write_ipa(ipa)
            validate_ipa(ipa, Publication(SHA, 42), APP)
            for changes in (
                {"CFBundleIdentifier": "com.stuff.where"},
                {"WhereAudience": "beta"},
                {"InstallerGitStatus": "dirty"},
                {"WhereSwiftOptimizationLevel": "-Onone"},
                {"WhereConfiguration": "Release"},
                {"InstallerGitSHA": "b" * 40},
            ):
                with self.subTest(changes=changes):
                    write_ipa(ipa, changes)
                    with self.assertRaises(ValueError):
                        validate_ipa(ipa, Publication(SHA, 42), APP)
            write_ipa(
                ipa,
                omit="Payload/Where.app/PlugIns/WhereWidgets.appex/embedded.mobileprovision",
            )
            with self.assertRaises(KeyError):
                validate_ipa(ipa, Publication(SHA, 42), APP)

    def test_finish_mutates_only_current_channels_and_records_install_link(self):
        with tempfile.TemporaryDirectory() as temporary:
            ipa = Path(temporary) / "Where.ipa"
            write_ipa(ipa)
            service = Mock()
            service.publish.return_value = IPA_URL
            current = Mock(return_value=pr_event()["pull_request"])
            summary = finish(Publication(SHA, 42), REPO, ipa, current, service).summary
            self.assertIn("[pr-42: install Where Dev]", summary)
            self.assertIn(SHA, summary)
            service.publish.assert_called_once()
            service.reset_mock()
            current.return_value = pr_event(labeled=False)["pull_request"]
            self.assertIn(
                "Skipped",
                finish(Publication(SHA, 42), REPO, ipa, current, service).summary,
            )
            service.publish.assert_not_called()
            finish(Retirement(42), REPO, None, current, service)
            self.assertEqual(service.method_calls, [])
            service.reset_mock()
            current.return_value = pr_event()["pull_request"]
            self.assertIn(
                "Skipped", finish(Retirement(42), REPO, None, current, service).summary
            )
            self.assertEqual(service.method_calls, [])

    def test_conflict_that_develops_during_archive_blocks_publication(self):
        with tempfile.TemporaryDirectory() as temporary:
            ipa = Path(temporary) / "Where.ipa"
            write_ipa(ipa)
            service = Mock()
            with self.assertRaisesRegex(ValueError, "has merge conflicts"):
                finish(
                    Publication(SHA, 42),
                    REPO,
                    ipa,
                    lambda _: pr_event(mergeable=False)["pull_request"],
                    service,
                )
            service.publish.assert_not_called()
            self.assertEqual(service.method_calls, [])

    def test_trusted_planner_emits_only_real_work(self):
        from Tools.InstallerKit.Distribution.Sources.installer_update_feed import (
            GitHubUpdateFeed,
        )

        with tempfile.TemporaryDirectory() as tmp:
            event = Path(tmp) / "event.json"

            def run(action, *responses, command="plan", trees=None):
                event.write_text(json.dumps(action))
                pending = iter([action["pull_request"], *responses])

                def fetch(path):
                    if "/git/trees/" in path:
                        return trees[path.rsplit("/", 1)[1]]
                    return next(pending)

                with (
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch",
                        side_effect=fetch,
                    ),
                    redirect_stdout(io.StringIO()) as stdout,
                    redirect_stderr(io.StringIO()) as stderr,
                ):
                    self.assertEqual(
                        main(
                            [
                                command,
                                "--event",
                                str(event),
                                "--event-name",
                                "pull_request_target",
                                "--repository",
                                REPO,
                                "--ref",
                                "refs/heads/main",
                                "--sha",
                                "b" * 40,
                            ]
                        ),
                        0,
                        stderr.getvalue(),
                    )
                return stdout.getvalue()

            variables = {
                name + "_DISTRIBUTION_ENABLED": "true"
                for name in ("WHERE", "THROW", "MRREVIEW")
            }
            with (
                patch.dict(
                    os.environ,
                    GH_TOKEN="fixture",
                    INSTALLER_VARIABLES=json.dumps(variables),
                    GITHUB_RUN_ATTEMPT="1",
                ),
                patch.object(GitHubUpdateFeed, "load_for_deployment") as catalog,
                patch.object(GitHubUpdateFeed, "retire") as retire,
            ):
                trees = source_trees(SHA, "Throw", APP.source_directory)
                self.assertEqual(
                    run(pr_event(), trees=trees),
                    f'action=publish\nsha={SHA}\nchannel=pr-42\napps=["where","throw"]\n',
                )
                trees[SHA]["tree"][0]["type"] = "blob"
                blocked = run(pr_event(), trees=trees)
                self.assertIn('apps=["where"]\n', blocked)
                self.assertIn("blocked=throw\n", blocked)
                missing = run(pr_event(), trees=source_trees(SHA, "Throw"))
                self.assertIn('apps=["throw"]\n', missing)
                self.assertIn("blocked=where\n", missing)
                catalog.assert_not_called()
                os.environ["INSTALLER_VARIABLES"] = "{}"
                closed = pr_event("closed", state="closed")
                catalog.return_value = {"apps": []}
                skip = "action=skip\nsha=\nchannel=\napps=[]\n"
                self.assertEqual(run(closed), skip)
                channel = {"name": "pr-42", "active": False, "releases": []}
                catalog.return_value["apps"].append(
                    {"id": "disabled", "channels": [channel]}
                )
                self.assertEqual(run(closed), skip)
                with patch.dict(
                    os.environ, GITHUB_RUN_ATTEMPT="2", GITHUB_RUN_ID="123"
                ):
                    for outcome in ("skipped", "success", "failure"):
                        job = {"name": "retire", "conclusion": outcome}
                        output = run(closed, {"jobs": [job]})
                        if outcome == "failure":
                            self.assertIn("action=retire", output)
                        else:
                            self.assertEqual(output, skip)
                channel["active"] = True
                self.assertEqual(
                    run(closed),
                    "retire=true\naction=retire\nsha=\nchannel=pr-42\napps=[]\n",
                )
                retire.assert_not_called()
                run(closed, command="retire")
                retire.assert_called_once()
                self.assertEqual(retire.call_args.args[0], 42)

    def test_retirement_module_entry_point_rechecks_live_pr_and_deploys(self):
        import subprocess
        import sys
        from Tools.repository import repository_root

        # Run the controller as __main__. The feed imports the module by name.
        script = """
import runpy
from unittest.mock import Mock
from Tools.InstallerKit.Distribution.Sources import github_api
github_api.request_json = Mock(return_value={"number": 42, "state": "closed"})
from Tools.InstallerKit.Distribution.Sources.installer_update_feed import GitHubUpdateFeed
channel = {"name": "pr-42", "active": True, "releases": []}
GitHubUpdateFeed.load = Mock(return_value=({"apps": [{"id": "where", "channels": [channel]}]}, "revision"))
try:
    runpy.run_module("Tools.InstallerKit.Distribution.Sources.installer_distribution", run_name="__main__")
finally:
    methods = [call.args[0].get_method() for call in github_api.request_json.call_args_list]
    assert methods == ["GET", "PUT", "POST"], methods
"""
        with tempfile.TemporaryDirectory() as tmp:
            event = Path(tmp) / "event.json"
            event.write_text(json.dumps(pr_event("closed", state="closed")))
            subprocess.run(
                [
                    sys.executable,
                    "-c",
                    script,
                    "retire",
                    "--event",
                    str(event),
                    "--event-name",
                    "pull_request_target",
                    "--repository",
                    REPO,
                    "--ref",
                    "refs/heads/main",
                    "--sha",
                    "b" * 40,
                ],
                env={"PATH": os.environ["PATH"], "GH_TOKEN": "fixture"},
                cwd=repository_root(__file__),
                check=True,
            )

    def test_manual_retirement_can_redeploy_after_the_final_request_is_removed(self):
        from Tools.InstallerKit.Distribution.Sources.installer_update_feed import (
            GitHubUpdateFeed,
        )

        catalog = {
            "apps": [
                {
                    "id": "where",
                    "channels": [{"name": "pr-42", "active": False, "releases": []}],
                }
            ]
        }
        with (
            tempfile.TemporaryDirectory() as tmp,
            patch.dict(os.environ, GH_TOKEN="fixture", GITHUB_RUN_ATTEMPT="2"),
            patch.object(GitHubUpdateFeed, "load", return_value=(catalog, "saved")),
            patch.object(GitHubUpdateFeed, "request") as request,
            patch(
                "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch"
            ) as fetch,
            redirect_stderr(io.StringIO()) as stderr,
        ):
            event = Path(tmp) / "event.json"
            event.write_text(
                json.dumps(
                    {
                        "repository": {"full_name": REPO},
                        "inputs": {"pull_request": "42"},
                    }
                )
            )
            args = [
                "retire",
                "--event",
                str(event),
                "--event-name",
                "workflow_dispatch",
                "--repository",
                REPO,
                "--sha",
                SHA,
                "--ref",
            ]
            self.assertEqual(main([*args, "refs/heads/other"]), 1)
            fetch.assert_not_called()
            request.assert_not_called()
            for live in (pr_event(state="closed"), labeled()):
                fetch.return_value = live["pull_request"]
                self.assertEqual(main([*args, "refs/heads/main"]), 0, stderr.getvalue())
                request.assert_called_once_with(
                    "POST",
                    "actions/workflows/installer-pages.yml/dispatches",
                    {"ref": "main"},
                )
                request.reset_mock()

    def test_cli_writes_action_outputs_and_fails_closed_on_api_errors(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            event_path = root / "event.json"
            output = root / "output"
            event_path.write_text(json.dumps(pr_event()))
            arguments = [
                "plan",
                "--app",
                "where",
                "--event",
                str(event_path),
                "--event-name",
                "pull_request_target",
                "--repository",
                REPO,
                "--ref",
                "refs/heads/main",
                "--sha",
                "b" * 40,
                "--output",
                str(output),
            ]
            with (
                patch(
                    "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch",
                    side_effect=where_checkout(pr_event()["pull_request"]),
                ),
                redirect_stdout(io.StringIO()),
            ):
                self.assertEqual(main(arguments), 0)
            self.assertEqual(
                output.read_text(), f"action=publish\nsha={SHA}\nchannel=pr-42\n"
            )
            output.unlink()
            with (
                patch(
                    "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch",
                    side_effect=ValueError("HTTP 403"),
                ),
                redirect_stderr(io.StringIO()) as stderr,
            ):
                self.assertEqual(main(arguments), 1)
            self.assertIn("HTTP 403", stderr.getvalue())
            self.assertFalse(output.exists())

    def test_cli_fails_without_build_outputs_for_conflicting_or_unresolved_prs(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            event_path = root / "event.json"
            output = root / "output"
            event_path.write_text(json.dumps(pr_event()))
            arguments = [
                "plan",
                "--app",
                "where",
                "--event",
                str(event_path),
                "--event-name",
                "pull_request_target",
                "--repository",
                REPO,
                "--ref",
                "refs/heads/main",
                "--sha",
                "b" * 40,
                "--output",
                str(output),
            ]
            for mergeable, message in (
                (False, "PR #42 has merge conflicts"),
                (None, "Rerun this workflow"),
                ("true", "invalid mergeability status"),
            ):
                with (
                    self.subTest(mergeable=mergeable),
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch",
                        return_value=pr_event(mergeable=mergeable)["pull_request"],
                    ) as fetch,
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_distribution.time.sleep"
                    ) as sleep,
                    redirect_stdout(io.StringIO()) as stdout,
                    redirect_stderr(io.StringIO()) as stderr,
                ):
                    self.assertEqual(main(arguments), 1)
                    self.assertEqual(stdout.getvalue(), "")
                    self.assertIn(message, stderr.getvalue())
                    self.assertFalse(output.exists())
                    self.assertLessEqual(fetch.call_count, 5)
                    self.assertLessEqual(
                        sum(call.args[0] for call in sleep.call_args_list), 30
                    )

    def test_cli_retires_conflicting_pr_pages_without_an_archive(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            event_path = root / "event.json"
            output = root / "output"
            arguments = [
                "--app",
                "where",
                "--event",
                str(event_path),
                "--event-name",
                "pull_request_target",
                "--repository",
                REPO,
                "--ref",
                "refs/heads/main",
                "--sha",
                "b" * 40,
                "--output",
                str(output),
            ]
            for event in (
                pr_event("unlabeled", labeled=False, mergeable=False),
                pr_event("closed", state="closed", mergeable=None),
            ):
                event_path.write_text(json.dumps(event))
                with (
                    self.subTest(event=event),
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch",
                        return_value=event["pull_request"],
                    ),
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_distribution.GitHubReleases"
                    ) as service,
                    redirect_stdout(io.StringIO()) as stdout,
                    redirect_stderr(io.StringIO()) as stderr,
                ):
                    self.assertEqual(main(["plan"] + arguments), 0)
                    self.assertEqual(
                        output.read_text(), "action=retire\nsha=\nchannel=pr-42\n"
                    )
                    output.unlink()
                    self.assertEqual(
                        main(["finish", "--source-sha", ""] + arguments), 0
                    )
                    self.assertIn("Selected pr-42 for retirement", stdout.getvalue())
                    self.assertIn("Selected pr-42 for retirement", output.read_text())
                    self.assertEqual(stderr.getvalue(), "")
                    service.assert_not_called()
                    output.unlink()

    def test_cli_receipt_requires_successful_upload_and_matching_build_identity(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            event = root / "event.json"
            event.write_text(json.dumps(pr_event()))
            ipa, receipt = root / "Where.ipa", root / "receipt.json"
            feed_url = "https://fixture.github.io/Stuff/updates.json"
            metadata = {
                "InstallerAppID": "where",
                "InstallerRepositoryURL": "https://github.com/fixture/Stuff",
                "InstallerChannel": "pr-42",
                "InstallerRun": "2",
                "InstallerAttempt": "1",
                "InstallerGitSHA": SHA,
                "InstallerFeedURL": feed_url,
            }
            args = [
                "finish",
                "--app",
                "where",
                "--event",
                str(event),
                "--event-name",
                "pull_request_target",
                "--repository",
                REPO,
                "--ref",
                "refs/heads/main",
                "--sha",
                "b" * 40,
                "--ipa",
                str(ipa),
                "--receipt",
                str(receipt),
                "--run",
                "2",
                "--attempt",
                "1",
                "--feed-url",
                feed_url,
            ]
            with (
                patch(
                    "Tools.InstallerKit.Distribution.Sources.installer_distribution.GitHubReleases"
                ) as service,
                patch(
                    "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch",
                    return_value=pr_event()["pull_request"],
                ),
                patch(
                    "Tools.InstallerKit.Distribution.Sources.installer_update_feed.GitHubUpdateFeed"
                ) as feed,
                redirect_stdout(io.StringIO()),
                redirect_stderr(io.StringIO()),
            ):
                feed.return_value.load.return_value = (
                    {"schemaVersion": 3, "apps": []},
                    None,
                )
                write_ipa(ipa, {**metadata, "InstallerChannel": "main"})
                self.assertEqual(main(args), 1)
                service.assert_not_called()
                write_ipa(ipa, metadata)
                service.return_value.publish.side_effect = ValueError("upload rejected")
                self.assertEqual(main(args), 1)
                self.assertFalse(receipt.exists())
                service.return_value.publish.side_effect = None
                service.return_value.publish.return_value = IPA_URL
                self.assertEqual(main(args), 0)
                self.assertEqual(json.loads(receipt.read_text())["run"], "2")
                self.assertEqual(
                    json.loads(receipt.read_text())["buildDetails"],
                    {
                        "version": "0.9.2",
                        "minimumOSVersion": "27.0",
                        "sizeBytes": ipa.stat().st_size,
                    },
                )
                receipt.unlink()
                for key in ("CFBundleShortVersionString", "MinimumOSVersion"):
                    write_ipa(ipa, {**metadata, key: "invalid"})
                    service.reset_mock()
                    with (
                        self.subTest(key=key),
                        redirect_stdout(io.StringIO()) as stdout,
                        redirect_stderr(io.StringIO()) as stderr,
                    ):
                        self.assertEqual(main(args), 1)
                    self.assertEqual(stdout.getvalue(), "")
                    self.assertIn("Build details", stderr.getvalue())
                    self.assertFalse(receipt.exists())
                    service.return_value.publish.assert_not_called()
                write_ipa(ipa, metadata)
                service.reset_mock()
                feed.return_value.load.return_value = (
                    {
                        "apps": [
                            {
                                "id": "where",
                                "channels": [
                                    {
                                        "name": "pr-42",
                                        "releases": [{"id": {"run": 3, "attempt": 1}}],
                                    }
                                ],
                            }
                        ]
                    },
                    "revision",
                )
                self.assertEqual(main(args), 0)
                self.assertFalse(receipt.exists())
                service.assert_not_called()

    def test_missing_app_source_skips_build_but_never_suppresses_retirement(self):
        from Tools.InstallerKit.Registry.Sources.installer_apps import load_app
        from Tools.InstallerKit.Distribution.Sources.installer_distribution import (
            source_available,
            Retirement,
        )

        publication = Publication(SHA, 42)
        for app_id in ("throw", "mrreview"):
            with self.subTest(app=app_id):
                app = load_app(app_id)
                trees = source_trees(SHA, "Apple/Apps/MrReview/Tools")
                fetch = Mock(side_effect=lambda path: trees[path.rsplit("/", 1)[1]])
                self.assertFalse(source_available(app, publication, REPO, fetch))
                trees = source_trees(SHA, app.source_directory)
                self.assertTrue(source_available(app, publication, REPO, fetch))
                fetch.reset_mock()
                self.assertTrue(source_available(app, Retirement(42), REPO, fetch))
                fetch.assert_not_called()
                trees[SHA] = {"truncated": True, "tree": []}
                with self.assertRaises(ValueError):
                    source_available(app, publication, REPO, fetch)

    def test_nested_app_checks_each_tree_at_the_selected_revision(self):
        from Tools.InstallerKit.Distribution.Sources.installer_distribution import (
            source_available,
        )

        app = load_app("mrreview")
        plan = Publication(SHA, 42)

        def tree(name, sha, kind="tree"):
            return {
                "truncated": False,
                "tree": [{"type": kind, "path": name, "sha": sha}],
            }

        first = tree("Apple", "c" * 40)
        second = tree("Apps", "d" * 40)
        family = tree("MrReview", "e" * 40)
        server = Mock(side_effect=[first, second, family, tree("Tools", "f" * 40)])
        self.assertFalse(source_available(app, plan, REPO, server))
        fetch = Mock(side_effect=[first, second, family, tree("App", "f" * 40)])
        self.assertTrue(source_available(app, plan, REPO, fetch))
        self.assertEqual(
            [call.args[0] for call in fetch.call_args_list],
            [
                f"repos/{REPO}/git/trees/{sha}"
                for sha in (SHA, "c" * 40, "d" * 40, "e" * 40)
            ],
        )
        missing = Mock(side_effect=[first, {"truncated": False, "tree": []}])
        self.assertFalse(source_available(app, plan, REPO, missing))
        missing = Mock(side_effect=[first, {"truncated": False, "tree": []}])
        with self.assertRaisesRegex(ValueError, "Missing required app source"):
            source_available(APP, plan, REPO, missing)
        for path in ([first, tree("Apps", "d" * 40, "blob")], [tree("Apple", "bad")]):
            with self.assertRaises(ValueError):
                source_available(app, plan, REPO, Mock(side_effect=path))

    def test_cli_skips_absent_app_before_emitting_archive_work(self):
        with tempfile.TemporaryDirectory() as temporary:
            event = Path(temporary) / "event.json"
            event.write_text(json.dumps(pr_event()))
            output = Path(temporary) / "output"
            with (
                patch(
                    "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch",
                    side_effect=[
                        pr_event()["pull_request"],
                        {"truncated": False, "tree": []},
                    ],
                ),
                redirect_stdout(io.StringIO()) as stdout,
                redirect_stderr(io.StringIO()) as stderr,
            ):
                result = main(
                    [
                        "plan",
                        "--app",
                        "throw",
                        "--event",
                        str(event),
                        "--event-name",
                        "pull_request_target",
                        "--repository",
                        REPO,
                        "--ref",
                        "refs/heads/main",
                        "--sha",
                        "b" * 40,
                        "--output",
                        str(output),
                    ]
                )
            self.assertEqual(result, 0)
            self.assertEqual(output.read_text(), "action=skip\nsha=\nchannel=\n")
            self.assertEqual(stdout.getvalue(), output.read_text())
            self.assertIn("Skipping throw", stderr.getvalue())

    def test_manual_pr_dispatch_uses_live_head_and_keeps_opt_in(self):
        from Tools.InstallerKit.Distribution.Sources.installer_distribution import (
            event_plan,
        )

        event = {"repository": {"full_name": REPO}, "inputs": {"pull_request": "42"}}
        fetch = Mock(return_value=pr_event()["pull_request"])
        self.assertEqual(
            event_plan(
                "workflow_dispatch", event, REPO, "refs/heads/main", "b" * 40, fetch
            ),
            Publication(SHA, 42),
        )
        fetch.assert_called_once_with(f"repos/{REPO}/pulls/42")
        for pr in (
            pr_event(labeled=False),
            pr_event(fork=True),
            pr_event(state="closed"),
        ):
            with (
                self.subTest(pr=pr),
                self.assertRaisesRegex(ValueError, "labeled installable"),
            ):
                event_plan(
                    "workflow_dispatch",
                    event,
                    REPO,
                    "refs/heads/main",
                    "b" * 40,
                    Mock(return_value=pr["pull_request"]),
                )

    def test_manual_pr_dispatch_rejects_invalid_numbers_and_untrusted_refs(self):
        from Tools.InstallerKit.Distribution.Sources.installer_distribution import (
            event_plan,
        )

        for number in ("0", "-1", "01", "1/../../", 0, 42, True, False, None, "42\n"):
            event = {
                "repository": {"full_name": REPO},
                "inputs": {"pull_request": number},
            }
            with self.subTest(number=number), self.assertRaises(ValueError):
                event_plan(
                    "workflow_dispatch",
                    event,
                    REPO,
                    "refs/heads/main",
                    SHA,
                    Mock(side_effect=AssertionError("No API request expected")),
                )
        event = {"repository": {"full_name": REPO}, "inputs": {"pull_request": "42"}}
        fetch = Mock(side_effect=AssertionError("No API request expected"))
        self.assertIsNone(
            event_plan(
                "workflow_dispatch", event, REPO, "refs/heads/feature", SHA, fetch
            )
        )
        event["repository"]["full_name"] = "other/Stuff"
        self.assertIsNone(
            event_plan("workflow_dispatch", event, REPO, "refs/heads/main", SHA, fetch)
        )

    def test_manual_dispatch_without_pr_retains_main_behavior(self):
        from Tools.InstallerKit.Distribution.Sources.installer_distribution import (
            event_plan,
        )

        fetch = Mock(side_effect=AssertionError("No PR lookup expected"))
        for inputs in ({}, {"pull_request": ""}):
            event = {"repository": {"full_name": REPO}, "inputs": inputs}
            self.assertEqual(
                event_plan(
                    "workflow_dispatch", event, REPO, "refs/heads/main", SHA, fetch
                ),
                Publication(SHA, None),
            )

    def test_manual_pr_dispatch_command_emits_pr_channel_instead_of_main(self):
        with tempfile.TemporaryDirectory() as temporary:
            event = Path(temporary) / "event.json"
            event.write_text(
                json.dumps(
                    {
                        "repository": {"full_name": REPO},
                        "inputs": {"pull_request": "42"},
                    }
                )
            )
            with (
                patch(
                    "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch",
                    side_effect=where_checkout(pr_event()["pull_request"]),
                ),
                redirect_stdout(io.StringIO()) as stdout,
                redirect_stderr(io.StringIO()) as stderr,
            ):
                result = main(
                    [
                        "plan",
                        "--app",
                        "where",
                        "--event",
                        str(event),
                        "--event-name",
                        "workflow_dispatch",
                        "--repository",
                        REPO,
                        "--ref",
                        "refs/heads/main",
                        "--sha",
                        "b" * 40,
                    ]
                )
                self.assertEqual(result, 0, stderr.getvalue())
                self.assertIn(
                    f"action=publish\nsha={SHA}\nchannel=pr-42\n", stdout.getvalue()
                )

    def test_manual_pr_plan_to_completion_keeps_archive_identity_when_live_state_changes(
        self,
    ):
        current = pr_event()["pull_request"]
        advanced = {**current, "head": {**current["head"], "sha": "c" * 40}}
        cases = [
            ("unchanged", current),
            ("advanced", advanced),
            ("unlabeled", pr_event(labeled=False)["pull_request"]),
            ("closed", pr_event(state="closed")["pull_request"]),
            ("fork", pr_event(fork=True)["pull_request"]),
        ]
        for name, live in cases:
            with self.subTest(name=name), tempfile.TemporaryDirectory() as temporary:
                root = Path(temporary)
                event, ipa, receipt = (
                    root / "event.json",
                    root / "app.ipa",
                    root / "receipt.json",
                )
                event.write_text(
                    json.dumps(
                        {
                            "repository": {"full_name": REPO},
                            "inputs": {"pull_request": "42"},
                        }
                    )
                )
                common = [
                    "--app",
                    "where",
                    "--event",
                    str(event),
                    "--event-name",
                    "workflow_dispatch",
                    "--repository",
                    REPO,
                    "--ref",
                    "refs/heads/main",
                    "--sha",
                    "b" * 40,
                ]
                with (
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch",
                        side_effect=where_checkout(current),
                    ),
                    redirect_stdout(io.StringIO()) as planned,
                ):
                    self.assertEqual(main(["plan"] + common), 0)
                outputs = dict(
                    line.split("=", 1) for line in planned.getvalue().splitlines()
                )
                write_ipa(
                    ipa,
                    {
                        "InstallerRepositoryURL": f"https://github.com/{REPO}",
                        "InstallerChannel": outputs["channel"],
                        "InstallerGitSHA": outputs["sha"],
                        "InstallerRun": "2",
                        "InstallerAttempt": "1",
                        "InstallerFeedURL": FEED_URL,
                    },
                )
                args = [
                    "finish",
                    *common,
                    "--source-sha",
                    outputs["sha"],
                    "--ipa",
                    str(ipa),
                    "--receipt",
                    str(receipt),
                    "--run",
                    "2",
                    "--attempt",
                    "1",
                    "--feed-url",
                    FEED_URL,
                ]
                with (
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch",
                        return_value=live,
                    ),
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_update_feed.GitHubUpdateFeed"
                    ) as feed,
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_distribution.GitHubReleases"
                    ) as service,
                    redirect_stdout(io.StringIO()) as stdout,
                    redirect_stderr(io.StringIO()) as stderr,
                ):
                    feed.return_value.load.return_value = (
                        {"schemaVersion": 3, "apps": []},
                        None,
                    )
                    service.return_value.publish.return_value = IPA_URL
                    self.assertEqual(main(args), 0, stderr.getvalue())
                    self.assertEqual(stderr.getvalue(), "")
                    if name == "unchanged":
                        service.return_value.publish.assert_called_once()
                        result = json.loads(receipt.read_text())
                        self.assertEqual(
                            (result["sha"], result["channel"]), (SHA, "pr-42")
                        )
                    else:
                        service.return_value.publish.assert_not_called()
                        self.assertIn(
                            "Skipped: the branch, label, or pull request state changed.",
                            stdout.getvalue(),
                        )
                        self.assertFalse(receipt.exists())

    def test_manual_pr_completion_requires_planned_sha_and_rejects_wrong_ipa(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            event, ipa, receipt = (
                root / "event.json",
                root / "app.ipa",
                root / "receipt.json",
            )
            event.write_text(
                json.dumps(
                    {
                        "repository": {"full_name": REPO},
                        "inputs": {"pull_request": "42"},
                    }
                )
            )
            write_ipa(
                ipa,
                {
                    "InstallerRepositoryURL": f"https://github.com/{REPO}",
                    "InstallerChannel": "pr-42",
                    "InstallerGitSHA": "c" * 40,
                    "InstallerRun": "2",
                    "InstallerAttempt": "1",
                    "InstallerFeedURL": FEED_URL,
                },
            )
            args = [
                "finish",
                "--app",
                "where",
                "--event",
                str(event),
                "--event-name",
                "workflow_dispatch",
                "--repository",
                REPO,
                "--ref",
                "refs/heads/main",
                "--sha",
                "b" * 40,
                "--ipa",
                str(ipa),
                "--receipt",
                str(receipt),
                "--run",
                "2",
                "--attempt",
                "1",
                "--feed-url",
                FEED_URL,
            ]
            for source in (
                [],
                ["--source-sha", ""],
                ["--source-sha", "main"],
                ["--source-sha", SHA],
            ):
                with (
                    self.subTest(source=source),
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_distribution.github_fetch"
                    ) as fetch,
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_update_feed.GitHubUpdateFeed"
                    ) as feed,
                    patch(
                        "Tools.InstallerKit.Distribution.Sources.installer_distribution.GitHubReleases"
                    ) as service,
                    redirect_stdout(io.StringIO()) as stdout,
                    redirect_stderr(io.StringIO()) as stderr,
                ):
                    self.assertEqual(main(args + source), 1)
                    self.assertIn(
                        "InstallerGitSHA"
                        if source == ["--source-sha", SHA]
                        else "--source-sha",
                        stderr.getvalue(),
                    )
                    self.assertEqual(stdout.getvalue(), "")
                    self.assertFalse(receipt.exists())
                    fetch.assert_not_called()
                    feed.assert_not_called()
                    service.assert_not_called()

    def test_completion_plan_keeps_event_identity_and_trusted_controller_gate(self):
        from Tools.InstallerKit.Distribution.Sources.installer_distribution import (
            completion_plan,
        )

        main_event = {"repository": {"full_name": REPO}, "after": SHA}
        for kind in ("push", "workflow_dispatch"):
            with self.subTest(kind=kind):
                self.assertEqual(
                    completion_plan(
                        kind, main_event, REPO, "refs/heads/main", SHA, SHA
                    ),
                    Publication(SHA, None),
                )
                with self.assertRaisesRegex(ValueError, "does not match the event"):
                    completion_plan(
                        kind, main_event, REPO, "refs/heads/main", SHA, "b" * 40
                    )
        event = {"repository": {"full_name": REPO}, "inputs": {"pull_request": "42"}}
        self.assertIsNone(
            completion_plan(
                "workflow_dispatch", event, REPO, "refs/heads/feature", SHA, SHA
            )
        )
        event["repository"]["full_name"] = "other/Stuff"
        self.assertIsNone(
            completion_plan(
                "workflow_dispatch", event, REPO, "refs/heads/main", SHA, SHA
            )
        )
