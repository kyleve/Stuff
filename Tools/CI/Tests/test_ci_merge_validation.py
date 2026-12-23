import copy
from functools import cache
import io
import json
from pathlib import Path
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout
from unittest.mock import patch

from Tools.CI.Sources.ci_changes import classify_changes, classify_diff, main
from Tools.CI.Tests.Support.ci_repository import ci_repository
from Tools.Tests.Support.model_fixture import write_model


class MergedValidationTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temporary = tempfile.TemporaryDirectory()
        cls.addClassCleanup(temporary.cleanup)
        write_model(Path(temporary.name), "Baseline")
        cls.seed = ci_repository(temporary.name)
        cls.old_main = cls.seed.base
        cls.seed.git("switch", "main")
        cls.seed.write("app.py", "feature = True\n")
        cls.before = cls.seed.commit()
        cls.docs = cls.land(cls.seed, "docs", "README.md", "Document feature\n")

    def setUp(self):
        self.repo = self.seed.copy_for(self)
        self.root = self.repo.root
        self.repository = "example/Stuff"
        self.associate_pr(*self.docs)
        self.http = self.enter_patch(
            "Tools.CI.Sources.ci_merge_validation.build_opener"
        ).return_value.open
        self.http.side_effect = lambda req, timeout: io.BytesIO(
            json.dumps(
                self.responses[
                    req.full_url.removeprefix(
                        f"https://api.github.com/repos/{self.repository}/"
                    )
                ]
            ).encode()
        )
        self.actions = self.enter_patch(
            "Tools.CI.Sources.ci_merge_validation.validated_actions_run"
        )
        self.actions.return_value = (
            "https://github.com/example/Stuff/actions/runs/123",
            {
                "Web Checks & Tests": {
                    "steps": [
                        dict(
                            name="Verified web pipeline 11111111-1111-1111-1111-111111111111",
                            status="completed",
                            conclusion="success",
                        )
                    ]
                }
            },
        )
        self.native = self.enter_patch(
            "Tools.CI.Sources.ci_merge_validation.validated_native_run"
        )
        self.native.return_value = "https://app.circleci.com/workflow/example"
        self.sleep = self.enter_patch("Tools.CI.Sources.ci_merge_validation.sleep")

    def enter_patch(self, path):
        context = patch(path)
        self.addCleanup(context.stop)
        return context.start()

    @staticmethod
    def land(repo, branch, path, contents):
        repo.git("switch", "-c", branch)
        repo.write(path, contents)
        head = repo.commit()
        repo.git("switch", "main")
        repo.git("merge", "--squash", branch)
        repo.git("commit", "-m", f"Land {branch}")
        landed, tree = repo.git("rev-parse", "HEAD", "HEAD^{tree}").splitlines()
        return head, landed, tree

    def squash(self, branch, path, contents):
        self.associate_pr(*self.land(self.repo, branch, path, contents))

    def associate_pr(self, head, landed, tree):
        self.head, self.landed, self.tree = head, landed, tree
        self.pr = {
            "number": 18,
            "title": "Feature",
            "state": "closed",
            "merged_at": "2026-11-20T00:00:00Z",
            "merge_commit_sha": self.landed,
            "base": {"repo": {"full_name": self.repository}, "ref": "main"},
            "head": {"repo": {"full_name": self.repository}, "sha": self.head},
        }
        self.pulls_path = f"commits/{self.landed}/pulls?per_page=2"
        self.responses = {
            self.pulls_path: [self.pr],
            f"git/commits/{self.head}": {"sha": self.head, "tree": {"sha": self.tree}},
        }

    def land_mr_review(self):
        self.squash(
            "reader",
            "Apple/Apps/MrReview/MrReviewCore/Sources/Example.swift",
            "struct Example {}\n",
        )

    def classify(self, **overrides):
        arguments = dict(
            event="push",
            push_forced="false",
            branch="main",
            base=self.before,
            head=self.landed,
            repository=self.repository,
            force=False,
        )
        self.stderr = io.StringIO()
        with redirect_stderr(self.stderr):
            return classify_changes(self.root, **(arguments | overrides))

    def test_same_tree_squash_requires_both_provider_proofs(self):
        self.assertNotEqual(self.landed, self.head)
        result = self.classify()
        self.assertTrue(result.skip_validation)
        for url in (self.actions.return_value[0], self.native.return_value):
            self.assertIn(url, result.reason)
        jobs = json.loads((self.root / "Tools/CI/ci-validation-jobs.json").read_text())
        self.assertEqual(
            self.actions.call_args.args[1:],
            (18, self.head, self.tree, jobs["github_actions"]),
        )
        self.assertEqual(
            self.native.call_args.args[1:],
            (self.head, self.repository, 18, jobs["circleci"]),
        )
        self.sleep.assert_not_called()

    def test_landed_guide_inherits_native_consumer_with_or_without_push_base(self):
        self.repo.write(
            "Tests/Project.swift",
            'unitTests(name: "ToolsSnapshotTests", sources: .paths(["//Tools/**"]))',
        )
        self.repo.write(
            "Docs/.ciconfig", '{"version":1,"alsoTests":["ToolsSnapshotTests"]}'
        )
        self.before = self.repo.commit()
        self.squash("declared", "Docs/Sub/Guide.md", "rendered guide")
        self.responses["activity?ref=refs/heads/main&per_page=1"] = [self.main_update()]
        for before in (self.before, ""):
            result = self.classify(base=before)
            self.assertEqual(result.reason_code, "declared_consumer")
            self.assertEqual(result.selection, "full")
        self.actions.assert_not_called()
        self.native.assert_not_called()

    def test_documentation_proof_requires_the_entire_push_and_both_providers(self):
        result = self.classify(base=self.before)
        self.assertTrue(result.skip_validation)
        self.assertIn("documentation-only push", result.reason)
        self.assertTrue(self.native.call_args.kwargs["skip_native"])
        self.native.reset_mock()
        self.require_proof("documentation")
        # The associated PR and final commit contain only Markdown. The push
        # also included a previous commit changing app.py.
        for base in (self.old_main, self.landed, "f" * 40, "unknown"):
            with self.subTest(base=base):
                self.assertFalse(self.classify(base=base).skip_validation)
        self.native.assert_not_called()
        self.native.return_value = None
        self.assertFalse(self.classify(base=self.before).skip_validation)

    def test_documentation_merge_command_emits_skip_and_verification_diagnostic(self):
        self.assert_merge_command("documentation-only push")

    def test_scoped_merge_command_reuses_only_a_fully_covered_push(self):
        self.land_mr_review()
        # This range includes the preceding documentation squash too.
        self.assert_merge_command("Mr Review push")
        self.assertTrue(self.native.call_args.kwargs["mr_review_only"])
        self.assertFalse(self.native.call_args.kwargs["skip_native"])
        self.native.reset_mock()
        self.require_proof("review")
        for base in (self.old_main, self.landed, "f" * 40, "unknown"):
            with self.subTest(base=base):
                result = self.classify(base=base)
                self.assertFalse(result.skip_validation)
                self.assertEqual(result.selection, "full")
        self.native.assert_not_called()
        self.native.return_value = None
        self.assertFalse(self.classify(base=self.before).skip_validation)

    def main_update(self):
        return {
            "activity_type": "pr_merge",
            "timestamp": self.pr["merged_at"],
            "ref": "refs/heads/main",
            "before": self.before,
            "after": self.landed,
        }

    def test_tool_push_requires_both_tool_checks_and_the_native_skip(self):
        self.squash("report", "Tools/Reports/Sources/ci_cost.py", "# report")
        self.require_proof("tools")
        self.assertEqual(self.classify().selection, "reused")
        self.assertTrue(self.native.call_args.kwargs["skip_native"])
        self.native.reset_mock()
        self.assertEqual(self.classify(base=self.old_main).selection, "full")
        self.native.assert_not_called()
        self.native.return_value = None
        self.assertEqual(self.classify().selection, "full")

    def test_subway_mosaic_push_requires_the_skipped_job_and_exact_landed_scope(self):
        self.squash(
            "mosaic", "Web/SubwayMosaic/src/sign.ts", "export const size = 72\n"
        )
        self.require_proof("sites")
        self.assert_merge_command("web push")
        self.responses["activity?ref=refs/heads/main&per_page=1"] = [
            {**self.main_update(), "timestamp": "2026-11-19T23:59:59Z"}
        ]
        self.assert_merge_command("web push", base="")
        self.assertTrue(self.native.call_args.kwargs["skip_native"])
        self.assertFalse(self.native.call_args.kwargs["mr_review_only"])
        self.native.reset_mock()
        self.assertFalse(self.classify(base=self.old_main).skip_validation)
        self.native.assert_not_called()
        self.native.return_value = None
        self.assertFalse(self.classify(base=self.before).skip_validation)

    def test_scoped_merge_uses_the_actual_previous_main_tip_for_circleci(self):
        self.land_mr_review()
        self.require_proof("review")
        path = "activity?ref=refs/heads/main&per_page=1"
        update = self.main_update()
        self.responses[path] = [update]
        self.assertTrue(self.classify(base="").skip_validation)
        self.responses[path] = [{**update, "before": self.old_main}]
        self.assertFalse(self.classify(base="").skip_validation)
        self.responses[path] = []
        self.assertFalse(self.classify(base="").skip_validation)

    def require_proof(self, selection, specs=()):
        def match(*args, decision, base_sha):
            if decision.selection == selection and decision.tla_specs == specs:
                return self.actions.return_value
            return None

        self.actions.side_effect = match

    def test_specification_push_requires_checked_models_and_native_skip(self):
        write_model(self.repo.root, "Compaction")
        self.squash("model", "Specifications/Where/Compaction/Current.cfg", "cfg")
        self.require_proof("independent", ("Compaction",))
        self.responses["activity?ref=refs/heads/main&per_page=1"] = [self.main_update()]
        self.assert_merge_command("TLA+ push", base="")
        self.assertTrue(self.native.call_args.kwargs["skip_native"])
        self.native.return_value = None
        result = self.classify()
        self.assertEqual(result.selection, "full")
        self.assertEqual(("Compaction",), result.tla_specs)

    def test_tests_and_source_pushes_require_every_model_and_native_coverage(self):
        write_model(self.repo.root, "Compaction")
        write_model(self.repo.root, "Visibility")
        self.squash(
            "tests", "Apple/Apps/Where/WhereCore/Tests/Replica.swift", "// test"
        )
        self.assert_requires_landed_specs(("Compaction", "Visibility"))
        self.native.reset_mock()
        self.squash(
            "source", "Apple/Apps/Where/WhereCore/Sources/Replica.swift", "// code"
        )
        self.assert_requires_landed_specs(("Compaction", "Visibility"))

    def test_same_tree_cannot_reuse_a_selection_with_a_different_merge_base(self):
        self.squash("tests", "Apple/Apps/Where/WhereUI/Tests/Widget.swift", "// test")
        divergent = self.repo.git(
            "commit-tree", self.tree, "-p", self.old_main, "-m", "Unrelated branch"
        )
        self.pr["head"]["sha"] = divergent
        self.responses[f"git/commits/{divergent}"] = {
            "sha": divergent,
            "tree": {"sha": self.tree},
        }
        self.assertFalse(self.classify().skip_validation)
        self.actions.assert_not_called()
        self.native.assert_not_called()

    def test_squash_outside_local_history_requires_pinned_ancestry(self):
        self.squash("tests", "Apple/Apps/Where/WhereUI/Tests/Widget.swift", "// test")
        head = "e" * 40
        self.pr["head"]["sha"] = head
        self.responses[f"git/commits/{head}"] = {
            "sha": head,
            "tree": {"sha": self.tree},
        }
        path = f"compare/{self.before}...{head}?per_page=1"
        comparison = {
            "status": "ahead",
            "base_commit": {"sha": self.before},
            "merge_base_commit": {"sha": self.before},
        }
        for mismatch in (
            {"status": "diverged"},
            {"base_commit": {"sha": self.old_main}},
            {"merge_base_commit": {"sha": self.old_main}},
        ):
            with self.subTest(mismatch=mismatch):
                self.responses[path] = comparison | mismatch
                self.assertFalse(self.classify().skip_validation)
        self.actions.assert_not_called()
        self.native.assert_not_called()
        self.responses[path] = comparison
        self.assertTrue(self.classify().skip_validation)
        for provider in (self.native, self.actions):
            self.assertEqual(provider.call_args.kwargs["base_sha"], self.before)

    def test_full_proof_cannot_rule_out_affected_models_without_a_valid_diff(self):
        self.responses["activity?ref=refs/heads/main&per_page=1"] = []
        for base in ("", self.landed, "f" * 40):
            with self.subTest(base=base):
                self.assertFalse(self.classify(base=base).skip_validation)
        self.native.assert_not_called()

    def test_circleci_full_push_checks_affected_models_even_without_a_base_sha(self):
        write_model(self.repo.root, "Compaction")
        self.squash(
            "source", "Apple/Apps/Where/WhereCore/Sources/Replica.swift", "// code"
        )
        self.responses["activity?ref=refs/heads/main&per_page=1"] = [self.main_update()]
        self.require_proof("native")
        self.assertFalse(self.classify(base="").skip_validation)
        self.native.assert_not_called()
        self.require_proof("native", ("Compaction",))
        self.assertTrue(self.classify(base="").skip_validation)
        for provider in (self.native, self.actions):
            self.assertEqual(provider.call_args.kwargs["base_sha"], self.before)

    def assert_requires_landed_specs(self, specs):
        # All four provider responses describe the same two immutable commits.
        # Keep classification real, but only read each pinned range once.
        with patch("Tools.CI.Sources.ci_changes.classify_diff", cache(classify_diff)):
            self.check_provider_coverage(specs)

    def check_provider_coverage(self, specs):
        for checked in ((), (*specs[:-1], "Other"), (*specs, "Extra")):
            with self.subTest(checked=checked):
                self.require_proof("native", checked)
                result = self.classify()
                self.assertEqual(result.selection, "full")
                self.assertEqual(specs, result.tla_specs)
        self.native.assert_not_called()
        self.require_proof("native", specs)
        self.assertTrue(self.classify().skip_validation)
        self.assertFalse(self.native.call_args.kwargs["skip_native"])

    def test_restricted_proof_must_match_the_landed_classification_exactly(self):
        self.require_proof("review")
        self.assertFalse(self.classify(base=self.before).skip_validation)
        self.land_mr_review()
        self.require_proof("documentation")
        self.assertFalse(self.classify(base=self.before).skip_validation)
        self.native.assert_not_called()

    def assert_merge_command(self, reason, *, base=None):
        stdout, stderr = io.StringIO(), io.StringIO()
        with (
            patch(
                "Tools.CI.Sources.ci_changes.repository_root", return_value=self.root
            ),
            redirect_stdout(stdout),
            redirect_stderr(stderr),
        ):
            status = main(
                [
                    "--event",
                    "push",
                    "--branch",
                    "main",
                    "--push-forced",
                    "false",
                    "--repository",
                    self.repository,
                    "--head",
                    self.landed,
                    "--checkout",
                    self.landed,
                    "--base",
                    self.before if base is None else base,
                ]
            )
        self.assertEqual(status, 0)
        outputs = dict(line.split("=", 1) for line in stdout.getvalue().splitlines())
        self.assertEqual(outputs.pop("selection"), "reused")
        self.assertEqual(outputs.pop("tla_specs"), "")
        self.assertEqual(outputs.pop("tool_groups"), "all")
        self.assertEqual(set(outputs.values()), {"false"})
        self.assertIn(reason, stderr.getvalue())
        self.assertIn(self.native.return_value, stderr.getvalue())

    def test_circleci_uses_only_the_matching_main_ref_update_for_missing_before(self):
        self.require_proof("documentation")
        path = "activity?ref=refs/heads/main&per_page=1"
        update = self.main_update()
        self.responses[path] = [update]
        self.assertTrue(self.classify(base="").skip_validation)
        # The PR merged at midnight. CircleCI has no base SHA in its event.
        update["timestamp"] = "2026-11-19T23:59:59Z"
        self.assert_merge_command("documentation-only push", base="")
        self.sleep.assert_not_called()
        self.native.reset_mock()
        for updates in (
            [],
            [update, update],
            [{**update, "ref": "refs/heads/other"}],
            [{**update, "after": self.head}],
            [{**update, "timestamp": "2026-11-19T00:00:00Z"}],
            [{**update, "timestamp": "2026-11-19T23:59:58Z"}],
            [{**update, "timestamp": "2026-11-20T00:00:01Z"}],
            [{**update, "timestamp": "2026-11-20T00:00:00"}],
            [{**update, "timestamp": None}],
            [{**update, "activity_type": "push"}],
            [{**update, "before": self.old_main}],
            [{**update, "before": "invalid"}],
        ):
            with self.subTest(updates=updates):
                self.responses[path] = updates
                self.assertFalse(self.classify(base="").skip_validation)
        self.pr["merged_at"] = update["timestamp"] = "2026-11-31T00:00:00Z"
        self.responses[path] = [update]
        self.assertFalse(self.classify(base="").skip_validation)
        self.native.assert_not_called()

    def test_waits_for_empty_or_unmerged_pr_association(self):
        for initial in ([], [dict(self.pr, state="open", merged_at=None)]):
            with self.subTest(initial=initial):
                self.responses[self.pulls_path] = initial
                self.sleep.reset_mock()
                self.actions.reset_mock()
                self.native.reset_mock()
                self.sleep.side_effect = lambda seconds: self.responses.update(
                    {self.pulls_path: [self.pr]}
                )
                self.assertTrue(self.classify().skip_validation)
                self.sleep.assert_called_once_with(65)
                self.assertRegex(self.stderr.getvalue(), r"(?i)PR|pull request")
                self.actions.assert_called_once()
                self.native.assert_called_once()

    def test_rechecks_pr_tree_and_both_providers_after_delayed_native_result(self):
        self.native.side_effect = [None, self.native.return_value]
        self.assertTrue(self.classify().skip_validation)
        self.sleep.assert_called_once_with(65)
        self.assertIn("CircleCI", self.stderr.getvalue())
        paths = [
            call.args[0].full_url.removeprefix(
                f"https://api.github.com/repos/{self.repository}/"
            )
            for call in self.http.call_args_list
        ]
        self.assertEqual(paths, [self.pulls_path, f"git/commits/{self.head}"] * 2)
        self.assertEqual(self.actions.call_count, 2)
        self.assertEqual(self.native.call_count, 2)
        first, retry = (call.kwargs["inventory"] for call in self.native.call_args_list)
        # The classifier and the provider check must agree within each attempt.
        # Even identical contents get a new verification after the delay.
        self.assertIsNot(first.versions[self.landed], retry.versions[self.landed])
        self.assertEqual(retry.versions[self.landed].identity, self.tree)

    def test_retry_cannot_reuse_a_previous_checkout(self):
        self.native.side_effect = [None, self.native.return_value]
        self.sleep.side_effect = lambda seconds: self.repo.git(
            "checkout", "--detach", self.head
        )
        self.assertFalse(self.classify().skip_validation)
        self.sleep.assert_called_once_with(65)
        self.native.assert_called_once()

    def test_retry_rejects_a_newly_disqualifying_tree(self):
        self.native.side_effect = [None, self.native.return_value]
        self.sleep.side_effect = lambda seconds: self.responses[
            f"git/commits/{self.head}"
        ]["tree"].update(sha="f" * 40)
        self.assertFalse(self.classify().skip_validation)
        self.sleep.assert_called_once_with(65)
        self.actions.assert_called_once()
        self.native.assert_called_once()

    def test_reports_last_missing_provider_after_one_retry(self):
        self.actions.side_effect = [self.actions.return_value, None]
        self.native.return_value = None
        result = self.classify()
        self.assertFalse(result.skip_validation)
        self.assertIn("CircleCI", self.stderr.getvalue())
        self.assertIn("GitHub Actions", result.reason)
        self.sleep.assert_called_once_with(65)
        self.assertEqual(self.actions.call_count, 2)
        self.native.assert_called_once()

    def test_persistently_missing_provider_retries_once_before_falling_back(self):
        for name, provider in (
            ("GitHub Actions", self.actions),
            ("CircleCI", self.native),
        ):
            with self.subTest(name=name):
                self.sleep.reset_mock()
                self.actions.reset_mock(side_effect=True)
                self.native.reset_mock(side_effect=True)
                provider.side_effect = [None, None]
                result = self.classify()
                self.assertFalse(result.skip_validation)
                self.sleep.assert_called_once_with(65)
                self.assertIn(name, self.stderr.getvalue())
                self.assertIn(name, result.reason)
                self.assertEqual(provider.call_count, 2)

    def test_missing_job_configuration_runs_full_ci(self):
        (self.root / "Tools/CI/ci-validation-jobs.json").unlink()
        self.assertFalse(self.classify().skip_validation)
        self.actions.assert_not_called()
        self.native.assert_not_called()
        self.sleep.assert_not_called()

    def test_unrelated_push_ambiguous_pr_fork_and_changed_tree_run_in_full(self):
        for prs in (
            [self.pr, self.pr],
            [dict(self.pr, merge_commit_sha=self.head)],
            [dict(self.pr, title="Fixture NO-CI")],
        ):
            with self.subTest(prs=prs):
                self.responses[self.pulls_path] = prs
                self.assertFalse(self.classify().skip_validation)
        fork = copy.deepcopy(self.pr)
        fork["head"]["repo"]["full_name"] = "another/Stuff"
        self.responses[self.pulls_path] = [fork]
        self.assertFalse(self.classify().skip_validation)
        self.responses[self.pulls_path] = [self.pr]
        self.responses[f"git/commits/{self.head}"]["tree"]["sha"] = "f" * 40
        self.assertFalse(self.classify().skip_validation)
        self.actions.assert_not_called()
        self.native.assert_not_called()
        self.sleep.assert_not_called()

    def test_manual_other_branches_publication_and_mismatched_checkout_do_not_lookup(
        self,
    ):
        for overrides in (
            {"force": True},
            {"push_forced": "true"},
            {"push_forced": ""},
            {"event": "workflow_dispatch"},
            {"event": "api"},
            {"branch": "topic"},
            {"head": self.head},
            {"repository": ""},
        ):
            with self.subTest(overrides=overrides):
                self.assertFalse(self.classify(**overrides).skip_validation)
        self.http.assert_not_called()
        self.sleep.assert_not_called()

    def test_api_errors_run_full_ci_without_logging_provider_data(self):
        self.http.side_effect = TimeoutError("sensitive provider response")
        result = self.classify()
        self.assertFalse(result.skip_validation)
        self.assertIn("TimeoutError", result.reason)
        self.assertNotIn("sensitive", result.reason)
        self.sleep.assert_not_called()
