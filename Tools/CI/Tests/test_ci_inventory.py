"""Exercise input identity and stability with real index and working-copy edits."""

import tempfile
import unittest
from unittest.mock import patch

from Tools import repository
from Tools.CI.Sources.ci_declarations import load_declarations, ownership_input
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.Tests.Support.git_repository import GitRepository


class InventoryTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.repo = GitRepository(temporary.name)
        self.root = self.repo.root
        self.inventory = Inventory(self.root)

    def test_same_tree_from_different_commits_and_same_blob_under_two_names(self):
        self.repo.write("first.py", "first")
        self.repo.write("second\nname.py", "first")
        head = self.repo.commit()
        root_tree = self.repo.git("rev-parse", "HEAD^{tree}")
        alias = self.repo.git("commit-tree", root_tree, "-p", head, "-m", "Other role")
        with (
            patch.object(
                repository, "git_entries", wraps=repository.git_entries
            ) as listings,
            patch.object(repository, "git_blobs", wraps=repository.git_blobs) as fetch,
        ):
            self.inventory.tree(head).load(["first.py", "second\nname.py"])
            self.assertEqual(
                self.inventory.tree(alias).read("second\nname.py"), b"first"
            )
            self.assertEqual(self.inventory.tree(root_tree).read("first.py"), b"first")
            self.assertEqual(listings.call_count, 1)
            self.assertEqual(fetch.call_count, 1)
            self.assertEqual(len(fetch.call_args.args[1]), 1)
        self.assertEqual(self.inventory.versions.keys(), {head, root_tree, alias})

    def test_declarations_share_one_workspace_parse_without_exposing_mutable_facts(
        self,
    ):
        self.repo.write("package.json", '{"workspaces":["Web/Site"]}')
        self.repo.write(
            "Web/Site/package.json",
            '{"name":"site","scripts":{"check":"check","test:unit":"test"}}',
        )
        self.repo.write(".ciconfig", '{"version":2,"alsoSuites":["site:site"]}')
        with patch.object(
            repository, "web_workspaces", wraps=repository.web_workspaces
        ) as parse:
            tree = self.inventory.tree(":worktree")
            view = tree.workspaces()
            del view["site"]["scripts"]["check"]
            additions = load_declarations(
                self.root, ":worktree", inventory=self.inventory
            )
            self.assertEqual(additions.suites("file"), {"site:site"})
            self.assertEqual(parse.call_count, 1)
        self.assertTrue(ownership_input("Tools/CI/Sources/ci_inventory.py"))

    def test_stage_changes_after_capture_invalidate_the_decision(self):
        stage = self.inventory.tree(":index")
        local = self.inventory.tree(":worktree")
        self.repo.write("app.py", "# new\n")
        self.repo.git("add", "app.py")
        self.assertEqual(stage.read("app.py"), b"original = True\n")
        with self.assertRaisesRegex(ValueError, "index changed"):
            self.inventory.check_stable()
        with self.assertRaisesRegex(ValueError, "Working copy changed"):
            local.read("app.py")
        self.assertEqual(
            Inventory(self.root).tree(":worktree").read("app.py"), b"# new\n"
        )

    def test_new_untracked_reader_and_executable_bit_after_read(self):
        for change in (
            lambda: self.repo.write("extra.py", "import app"),
            lambda: (self.root / "app.py").chmod(0o755),
        ):
            inventory = Inventory(self.root)
            tree = inventory.tree(":worktree")
            with patch.object(
                repository, "working_bytes", wraps=repository.working_bytes
            ) as read:
                tree.load(["app.py"])
                tree.read("app.py")
                self.assertEqual(read.call_count, 1)
            inventory.check_stable()
            change()
            with self.assertRaisesRegex(ValueError, "worktree changed"):
                inventory.check_stable()

    def test_unavailable_batch_cannot_look_like_an_empty_file(self):
        tree = self.inventory.tree(self.repo.base)
        with (
            patch.object(repository, "_git_bytes", return_value=b"missing\n"),
            self.assertRaises(ValueError),
        ):
            tree.read("app.py")
