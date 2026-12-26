import io
import tempfile
import unittest
from contextlib import redirect_stderr
from unittest.mock import patch

from Tools.CI.Sources.ci_changes import _docs_only, classify_changes
from Tools.CI.Tests.Support.ci_repository import ci_repository
from Tools.Tests.Support.model_fixture import write_model


class DocumentationFollowupTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        temporary = tempfile.TemporaryDirectory()
        cls.addClassCleanup(temporary.cleanup)
        cls.seed = ci_repository(temporary.name)

    def setUp(self):
        self.repo = self.seed.copy_for(self)
        self.repository = "example/Stuff"
        self.get = self.mock("github_reader").return_value
        self.actions = self.mock("verified_pr_attempt")
        self.matches = self.mock("matches_validation")
        self.web = {
            "Web Checks & Tests": {
                "steps": [
                    dict(
                        name="Verified web pipeline 11111111-1111-1111-1111-111111111111",
                        status="completed",
                        conclusion="success",
                    )
                ]
            }
        }
        self.matches.side_effect = lambda jobs, config, decision: (
            (jobs["skip"]) == (decision.selection == "reused")
        )
        self.native = self.mock("validated_native_run")
        self.actions.return_value = ("actions-url", dict(self.web, skip=False))
        self.native.return_value = "native-url"
        self.pr = {
            "number": 754,
            "state": "open",
            "base": {"ref": "main", "repo": {"full_name": self.repository}},
            "head": {"ref": "plan/mr-sync", "repo": {"full_name": self.repository}},
        }
        self.get.return_value = self.pr

    def mock(self, name):
        context = patch(f"Tools.CI.Sources.ci_followup.{name}")
        self.addCleanup(context.stop)
        return context.start()

    def classify(self, **overrides):
        head = overrides.get("head", self.repo.git("rev-parse", "HEAD"))
        self.pr["head"]["sha"] = head
        self.pr["base"]["sha"] = overrides.get("base", self.repo.base)
        arguments = dict(
            event="pull_request",
            base=self.repo.base,
            head=head,
            repository=self.repository,
            pr_number="754",
            force=False,
        )
        return classify_changes(self.repo.root, **(arguments | overrides))

    def change(self, path="README.md", content="Updated guide\n"):
        self.repo.write(path, content)
        return self.repo.commit()

    def history(self, *heads, conclusion="success"):
        self.get.side_effect = [
            self.pr,
            {
                "workflow_runs": [
                    {
                        "head_sha": sha,
                        "status": "completed",
                        "conclusion": conclusion if index == 0 else "success",
                    }
                    for index, sha in enumerate(heads)
                ]
            },
        ]

    def declared_base(self):
        self.repo.git("switch", "main")
        self.repo.write(
            "Tests/Project.swift",
            'unitTests(name: "ToolsSnapshotTests", sources: .paths(["//Tools/**"]))',
        )
        self.repo.write(
            "Docs/.ciconfig", '{"version":1,"alsoTests":["ToolsSnapshotTests"]}'
        )
        self.repo.write("README.md", "line\n" * 30)
        self.repo.base = self.repo.commit()
        self.repo.git("switch", "-c", "declared")

    def test_web_reader_prevents_reusing_a_previous_empty_assignment(self):
        self.repo.write("package.json", '{"workspaces":["Web/Reader"]}')
        self.repo.write("Web/Reader/package.json", '{"name":"reader"}')
        self.repo.write("Web/Reader/load.py", 'open("guide.md").read()')
        before = self.change("guide.md", "First")
        after = self.change("guide.md", "Edited")
        self.assertFalse(_docs_only(self.repo.root, before, after))

    def test_inherited_generator_cannot_reuse_earlier_documentation_checks(self):
        before = self.change(
            "Docs/.ciconfig", '{"version":2,"alsoSuites":["region:gis"]}'
        )
        head = self.change("Docs/sub/Guide.md")
        self.assertFalse(_docs_only(self.repo.root, before, head))
        changed = self.change(
            "Docs/.ciconfig", '{"version":2,"alsoSuites":["region:offline"]}'
        )
        self.assertFalse(_docs_only(self.repo.root, head, changed))

    def test_inherited_consumer_prevents_reuse_of_mixed_pr(self):
        self.declared_base()
        code = self.change("App.swift", "// code")
        head = self.change("Docs/sub/Guide.md")
        self.assertFalse(_docs_only(self.repo.root, code, head))
        result = self.classify()
        self.assertEqual(result.reason_code, "declared_consumer")
        self.assertFalse(result.skip_validation)
        self.actions.assert_not_called()
        self.repo.git("switch", "-c", "other", code)
        self.change("Plans/example/.ciconfig", "an inert example")
        self.assertEqual(self.classify().selection, "reused")
        self.repo.git("switch", "-c", "guide", code)
        self.change("Other/Guide.md")
        self.assertEqual(self.classify().selection, "reused")

    def test_merge_only_move_into_declared_directory_cannot_reuse(self):
        self.declared_base()
        self.repo.git("switch", "main")
        self.repo.git("mv", "README.md", "Docs/Guide.md")
        base = self.repo.commit()
        self.repo.git("switch", "declared")
        previous = self.change("App.swift")
        head = self.change("README.md", "line\n" * 30 + "new\n")
        self.assertTrue(_docs_only(self.repo.root, previous, head))
        tested = self.repo.git("merge-tree", "--write-tree", base, previous)
        current = self.repo.git("merge-tree", "--write-tree", base, head)
        self.assertFalse(_docs_only(self.repo.root, tested, current))
        self.assertFalse(self.classify(base=base).skip_validation)
        self.repo.git("merge", "--no-edit", "main")
        merge = self.repo.git("rev-parse", "HEAD")
        self.assertFalse(
            self.classify(base=base, head=head, checkout=merge).skip_validation
        )
        self.actions.assert_not_called()

    def test_full_run_must_cover_the_same_base_and_merged_tree(self):
        self.repo.git("switch", "main")
        base = self.change("other.py", "main = True")
        self.repo.git("switch", "topic")
        code = self.change("app.py", "change = True")
        self.change()
        result = self.classify(base=base)
        self.assertTrue(result.skip_validation)
        for text in (code, "actions-url", "native-url"):
            self.assertIn(text, result.reason)
        tree = self.repo.git("merge-tree", "--write-tree", base, code)
        self.assertNotEqual(tree, self.repo.git("rev-parse", f"{code}^{{tree}}"))
        self.get.assert_called_once_with("pulls/754")
        self.assertEqual(self.actions.call_args.args[1:4], (754, code, tree))
        self.assertEqual(self.native.call_args.args[1:4], (code, self.repository, 754))
        for provider in (self.actions, self.native):
            self.assertEqual(provider.call_args.kwargs["base_sha"], base)

    def test_repeated_docs_need_the_original_where_tests_and_models(self):
        write_model(self.repo.root, "Sync")
        self.change("Apple/Apps/Where/WhereCore/Tests/Sync.swift", "// cancelled")
        ran = self.change()
        middle = self.change("Plans/Proposal/figures.md")
        previous = self.change("Plans/Proposal/chart.svg")
        self.change("Plans/Proposal/cancelled.md")
        self.change("Plans/Proposal/README.md")
        self.history(previous, middle, ran)
        self.actions.side_effect = [
            ("a", dict(self.web, skip=True)),
            ("b", dict(self.web, skip=True)),
            ("c", dict(self.web, skip=False)),
        ]
        result = self.classify()
        self.assertTrue(result.skip_validation)
        self.assertFalse(result.run_native or result.tla_specs)
        expected = self.matches.call_args.args[-1]
        self.assertEqual(expected.tla_specs, ("Sync",))
        self.assertEqual(expected.selection, "native")
        self.assertEqual(
            [call.args[2] for call in self.actions.call_args_list],
            [previous, middle, ran],
        )
        self.assertIn("branch=plan%2Fmr-sync&per_page=100", self.get.call_args.args[0])
        self.assertEqual(
            [call.kwargs["skip_native"] for call in self.native.call_args_list],
            [True, True, False],
        )
        self.assertEqual(self.native.call_args.args[1], ran)

    def test_failed_or_cancelled_newer_attempt_blocks_older_success(self):
        code = self.change("App.swift")
        recent = self.change()
        self.change("Plans/Plan.md")
        for result in ("failure", "cancelled", None):
            with self.subTest(result=result):
                self.history(recent, code, conclusion=result)
                self.assertFalse(self.classify().skip_validation)
                self.actions.assert_not_called()
                self.native.assert_not_called()
        self.history(recent, code)
        self.actions.side_effect = [None, ("older", dict(self.web, skip=False))]
        self.assertFalse(self.classify().skip_validation)
        self.actions.assert_called_once()
        self.native.assert_not_called()

    def test_newer_missing_coverage_or_unconfirmed_skip_stops_reuse(self):
        code = self.change("App.swift")
        recent = self.change()
        self.change("Plans/Plan.md")
        for status in ("ran", "skip"):
            with self.subTest(status=status):
                self.history(recent, code)
                self.actions.return_value = (
                    "newer",
                    dict(self.web, skip=status == "skip"),
                )
                self.native.reset_mock()
                self.native.side_effect = [None, "older-success"]
                self.assertFalse(self.classify().skip_validation)
                self.native.assert_called_once()
                self.assertEqual(self.native.call_args.args[1], recent)

    def test_scoped_checks_require_complete_evidence_or_run_again(self):
        write_model(self.repo.root, "Sync")
        self.repo.commit()
        self.change()
        self.actions.return_value = None
        result = self.classify()
        self.assertFalse(result.skip_validation or result.run_native)
        self.assertEqual(result.tla_specs, ("Sync",))
        self.native.assert_not_called()
        self.actions.return_value = ("actions-url", dict(self.web, skip=False))
        self.native.return_value = None
        self.assertEqual(self.classify(), result)
        self.assertEqual(self.matches.call_args.args[-1], result)
        self.native.assert_called_once()
        self.assertTrue(self.native.call_args.kwargs["skip_native"])
        self.native.return_value = "verified"
        self.assertTrue(self.classify().skip_validation)
        self.assertTrue(self.classify(force=True).all_models)

    def test_report_refresh_can_reuse_tools_but_a_test_edit_cannot(self):
        tested = self.change("Tools/Reports/Sources/ci_cost.py", "# report")
        self.change("CI_COST.md")
        self.assertEqual(self.classify().selection, "reused")
        self.assertEqual(self.matches.call_args.args[-1].selection, "tools")
        self.assertTrue(self.native.call_args.kwargs["skip_native"])
        self.change("Tools/Reports/Tests/test_ci_cost.py", "# test")
        self.assertEqual(self.classify().selection, "tools")
        self.actions.assert_called_once()
        self.assertEqual(self.actions.call_args.args[2], tested)

    def test_renamed_document_in_the_merge_cannot_hide_a_build_input(self):
        self.repo.git("switch", "main")
        self.repo.git("mv", "README.md", "input.txt")
        base = self.repo.commit()
        self.repo.git("switch", "topic")
        self.change("app.py", "code")
        self.change()
        self.assertFalse(self.classify(base=base).skip_validation)
        self.actions.assert_not_called()

    def test_checkout_must_match_the_merge_of_the_event_revisions(self):
        self.change("Apple/Apps/Where/WhereUI/Tests/Widget.swift", "// test")
        head = self.change()
        self.repo.git("switch", "main")
        base = self.change("main.py", "# main")
        self.repo.git("merge", "--no-ff", "-m", "Test merge", "topic")
        checkout = self.repo.git("rev-parse", "HEAD")
        self.assertTrue(
            self.classify(base=base, head=head, checkout=checkout).skip_validation
        )
        other = self.change("Package.swift", "// a different graph")
        self.assertFalse(
            self.classify(base=base, head=head, checkout=other).skip_validation
        )
        self.native.assert_called_once()
        self.actions.assert_called_once()

    def test_docs_on_both_trees_cannot_change_the_pr_diff_base(self):
        self.repo.git("switch", "main")
        base = self.change("Other.md")
        self.repo.git("switch", "topic")
        self.change("Apple/Apps/Where/WhereUI/Tests/Widget.swift", "// test")
        self.repo.git("merge", "--no-ff", "--no-commit", "main")
        self.change()
        self.assertFalse(self.classify(base=base).skip_validation)
        self.actions.assert_not_called()

    def test_another_bundle_or_policy_change_needs_its_own_validation(self):
        self.change("Apple/Apps/Where/WhereUI/Tests/Widget.swift", "// test")
        self.change()
        self.assertTrue(self.classify().skip_validation)
        for path in (
            "Apple/Apps/Where/WhereCore/Tests/Store.swift",
            ".circleci/selection.py",
        ):
            with self.subTest(path=path):
                self.change(path, "// new input")
                self.assertFalse(self.classify().skip_validation)
        self.native.assert_called_once()
        self.actions.assert_called_once()

    def test_code_unsafe_docs_empty_or_unavailable_diff_cannot_reuse(self):
        self.change("app.py", "code")
        self.change()
        for options in (
            {"base": ""},
            {"force": True},
            {"pr_number": "0"},
            {"repository": ""},
        ):
            self.assertFalse(self.classify(**options).skip_validation)
        self.change("Resources/Guide.md")
        self.assertFalse(self.classify().skip_validation)
        (self.repo.root / "README.md").chmod(0o755)
        self.repo.commit()
        self.assertFalse(self.classify().skip_validation)
        self.repo.git("mv", "app.py", "Plans.md")
        self.repo.commit()
        self.assertFalse(self.classify().skip_validation)
        self.assertFalse(
            self.classify(base=self.repo.git("rev-parse", "HEAD")).skip_validation
        )
        self.get.assert_not_called()

    def test_fork_stale_event_and_api_errors_preserve_normal_selection(self):
        code = self.change("Apple/Apps/Where/WhereCore/Tests/Test.swift", "// test")
        self.change()
        self.pr["head"]["repo"]["full_name"] = "fork/Stuff"
        self.assertEqual(self.classify().selection, "native")
        self.pr["head"]["repo"]["full_name"] = self.repository
        self.get.return_value = dict(self.pr, head=dict(self.pr["head"], sha=code))
        self.assertEqual(self.classify().selection, "native")
        self.get.side_effect = TimeoutError("sensitive provider response")
        log = io.StringIO()
        with redirect_stderr(log):
            self.assertEqual(self.classify().selection, "native")
        self.assertNotIn("sensitive", log.getvalue())
        self.actions.assert_not_called()
