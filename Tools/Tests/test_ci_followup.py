import io
import tempfile
import unittest
from contextlib import redirect_stderr
from unittest.mock import patch

from Tools.ci_changes import classify_changes
from Tools.Tests.ci_test_support import GitRepository
from Tools.Tests.model_fixture import write_model


class DocumentationFollowupTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.repo = GitRepository(temporary.name)
        self.repository = "example/Stuff"
        self.get = self.mock("github_reader").return_value
        self.actions = self.mock("validated_actions_run")
        self.native = self.mock("validated_native_run")
        self.actions.return_value = "actions-url"
        self.native.return_value = "native-url"
        self.pr = {
            "number": 754,
            "state": "open",
            "base": {"ref": "main", "repo": {"full_name": self.repository}},
            "head": {"ref": "plan/mr-sync", "repo": {"full_name": self.repository}},
        }
        self.get.return_value = self.pr

    def mock(self, name):
        context = patch(f"Tools.ci_followup.{name}")
        self.addCleanup(context.stop)
        return context.start()

    def classify(self, **overrides):
        head = self.repo.git("rev-parse", "HEAD")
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
        self.change("Where/WhereCore/Tests/Sync.swift", "// cancelled")
        ran = self.change()
        middle = self.change("Plans/Proposal/figures.md")
        previous = self.change("Plans/Proposal/chart.svg")
        self.change("Plans/Proposal/cancelled.md")
        self.change("Plans/Proposal/README.md")
        self.get.side_effect = [
            self.pr,
            {"workflow_runs": [{"head_sha": sha} for sha in (previous, middle, ran)]},
        ]
        self.actions.side_effect = [None, "ran"]
        result = self.classify()
        self.assertTrue(result.skip_validation)
        self.assertFalse(result.run_native or result.tla_specs)
        expected = self.actions.call_args.kwargs["decision"]
        self.assertEqual(expected.tla_specs, ("Sync",))
        self.assertEqual(expected.selection, "native")
        self.assertEqual(
            [call.args[2] for call in self.actions.call_args_list], [previous, ran]
        )
        self.assertIn(
            "branch=plan%2Fmr-sync&status=success", self.get.call_args.args[0]
        )
        self.native.assert_called_once()
        self.assertEqual(self.native.call_args.args[1], ran)
        self.assertFalse(self.native.call_args.kwargs["skip_native"])

    def test_scoped_checks_require_complete_evidence_or_run_again(self):
        write_model(self.repo.root, "Sync")
        self.repo.commit()
        self.change()
        self.actions.return_value = None
        result = self.classify()
        self.assertFalse(result.skip_validation or result.run_native)
        self.assertEqual(result.tla_specs, ("Sync",))
        self.assertEqual(self.actions.call_args.kwargs["decision"], result)
        self.native.assert_not_called()
        self.actions.return_value = "ran"
        self.native.return_value = None
        self.assertEqual(self.classify(), result)
        self.native.assert_called_once()
        self.assertTrue(self.native.call_args.kwargs["skip_native"])
        self.native.return_value = "verified"
        self.assertTrue(self.classify().skip_validation)
        self.assertTrue(self.classify(force=True).all_models)

    def test_renamed_document_in_the_merge_cannot_hide_a_build_input(self):
        self.repo.git("switch", "main")
        self.repo.git("mv", "README.md", "input.txt")
        base = self.repo.commit()
        self.repo.git("switch", "topic")
        self.change("app.py", "code")
        self.change()
        self.assertFalse(self.classify(base=base).skip_validation)
        self.actions.assert_not_called()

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
        code = self.change("Where/WhereCore/Tests/Test.swift", "// test")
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
