"""Check the stack as it existed at checkout, including a previously merged PR."""

from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import verify_stack


def ref(branch):
    return {
        "ref": branch,
        "sha": f"{branch}-tip",
        "repo": {"id": 1, "full_name": "kyleve/Stuff"},
    }


def layer(number, base, head):
    return {
        "number": number,
        "state": "open",
        "merged_at": None,
        "base": ref(base),
        "head": ref(head),
    }


class StackTests(unittest.TestCase):
    def setUp(self):
        self.event = dict(
            CI_PR_NUMBER="3",
            CI_BASE_REF="lower",
            CI_BASE_SHA="lower-tip",
            CI_HEAD_SHA="topic-tip",
        )
        stack = {"number": 9, "id": 6, "base": ref("main")}
        self.pr = dict(layer(3, "lower", "topic"), stack=stack, merge_commit_sha="top")
        self.layers = [
            dict(layer(1, "main", "old"), state="closed", merged_at="yesterday"),
            layer(2, "main", "lower"),
            layer(3, "lower", "topic"),
            layer(4, "topic", "unrelated"),
        ]
        # Only the PR response includes the main commit in stack.base.
        self.stack = dict(
            stack, base={"ref": "main"}, open=True, pull_requests=self.layers
        )
        self.history = ["top bottom topic-tip", "bottom main-tip lower-tip"]

    def verify(self):
        calls = {"pulls/3": self.pr, "stacks/9": self.stack}
        verify_stack.verify(self.event, calls.pop, lambda count: self.history[:count])
        self.assertFalse(calls)

    def test_checks_only_open_layers_through_the_selected_pr(self):
        self.verify()

    def test_rejects_wrong_parent_order_missing_layer_or_stale_tip(self):
        for replacement in (
            "top lower-tip topic-tip",
            "top topic-tip bottom",
            "old bottom topic-tip",
        ):
            self.history[0] = replacement
            with self.subTest(replacement), self.assertRaises(ValueError):
                self.verify()
        self.history[0] = "top bottom topic-tip"
        original = self.layers
        for layers in (original[2:], original + [original[2]]):
            self.stack["pull_requests"] = layers
            with self.assertRaises(ValueError):
                self.verify()

    def test_requires_an_explicitly_open_stack(self):
        for value in (False, "false"):
            self.stack["open"] = value
            with self.subTest(value=value), self.assertRaises(ValueError):
                self.verify()

    def test_rejects_a_moved_base_even_when_the_merge_matches(self):
        self.layers[1]["head"]["ref"] = "moved"
        with self.assertRaises(ValueError):
            self.verify()
        self.layers[1]["head"] = ref("lower")
        self.event["CI_BASE_SHA"] = "other"
        with self.assertRaises(ValueError):
            self.verify()
