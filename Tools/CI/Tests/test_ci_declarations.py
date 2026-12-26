"""Additive ownership in sparse Git trees, the index and local previews."""

import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from Tools.CI.Sources.ci_declarations import InvalidDeclaration, load_declarations
from Tools.Tests.Support.git_repository import GitRepository


BUNDLES = {"ToolsSnapshotTests", "WhereCoreTests", "WhereTests"}


def declaration(*names):
    return json.dumps({"version": 1, "alsoTests": names})


class DeclarationTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="CI declarations ü ")
        self.addCleanup(temp.cleanup)
        self.repo = GitRepository(temp.name)
        self.root = self.repo.root

    def test_union_of_ancestors_and_revisions_in_a_sparse_checkout(self):
        self.repo.write(".ciconfig", declaration("WhereTests"))
        self.repo.write("Docs ü/.ciconfig", declaration("WhereTests", "WhereCoreTests"))
        self.repo.write("Plans/.ciconfig", "invalid example")
        old = self.repo.commit()
        self.repo.write("Docs ü/.ciconfig", declaration("ToolsSnapshotTests"))
        new = self.repo.commit()
        self.repo.git("sparse-checkout", "set", "Tools", ".circleci")
        self.assertFalse((self.root / "Docs ü").exists())
        with patch("subprocess.check_output", wraps=subprocess.check_output) as run:
            loaded = load_declarations(self.root, old, new, bundles=BUNDLES)
            self.assertEqual(loaded.consumers("Docs ü/Sub/Guide.md"), BUNDLES)
            self.assertEqual(loaded.consumers("Docs ü Plus/Guide.md"), {"WhereTests"})
            self.assertEqual(loaded.consumers("Plans/review.md"), set())
            self.assertEqual(
                list(loaded.for_path("Docs ü/File")), [".ciconfig", "Docs ü/.ciconfig"]
            )
        listings = [c.args[0][-1] for c in run.call_args_list if "ls-tree" in c.args[0]]
        self.assertCountEqual(
            listings,
            [self.repo.git("rev-parse", sha + "^{tree}") for sha in (old, new)],
        )
        batches = [
            c.kwargs["input"].splitlines()
            for c in run.call_args_list
            if "cat-file" in c.args[0]
        ]
        self.assertCountEqual([len(batch) for batch in batches], [2, 1])
        self.assertEqual(len(set().union(*batches)), 3)

    def test_mixed_declarations_keep_separate_provenance_across_revisions(self):
        self.repo.write(".ciconfig", '{"version":2,"alsoSuites":["region:gis"]}')
        self.repo.write("A/.ciconfig", declaration("WhereTests"))
        self.repo.write(
            "A/B/.ciconfig", '{"version":2,"alsoSuites":["region:offline"]}'
        )
        old = self.repo.commit()
        self.repo.write(
            "A/B/.ciconfig",
            '{"version":2,"alsoSuites":["region:gis"],"alsoTests":["WhereCoreTests"]}',
        )
        new = self.repo.commit()
        self.repo.git("sparse-checkout", "set", "Tools")
        loaded = load_declarations(self.root, old, new, bundles=BUNDLES)
        self.assertEqual(
            loaded.suites_for_path("A/B/file"),
            {
                ".ciconfig": {"region:gis"},
                "A/B/.ciconfig": {"region:gis", "region:offline"},
            },
        )
        self.assertEqual(
            loaded.for_path("A/B/file"),
            {"A/.ciconfig": {"WhereTests"}, "A/B/.ciconfig": {"WhereCoreTests"}},
        )
        self.assertEqual(loaded.suites("A/B/file"), {"region:gis", "region:offline"})
        self.assertEqual(loaded.suites("A/Beta/file"), {"region:gis"})
        self.assertFalse(loaded.suites("Plans/file"))
        self.assertEqual(loaded.origins[(".ciconfig", "region:gis")], {old, new})
        self.assertEqual(loaded.origins[("A/B/.ciconfig", "region:offline")], {old})
        self.assertEqual(loaded.origins[("A/B/.ciconfig", "WhereCoreTests")], {new})

    def test_suite_only_additions_survive_deletion_without_native_manifests(self):
        self.repo.write("A/.ciconfig", '{"version":2,"alsoSuites":["region:offline"]}')
        self.repo.git("add", "A")
        (self.root / "A/.ciconfig").unlink()
        self.repo.write("A/B/.ciconfig", '{"version":2,"alsoSuites":["region:gis"]}')
        loaded = load_declarations(self.root, ":index", ":worktree")
        self.assertEqual(loaded.suites("A/B/file"), {"region:gis", "region:offline"})
        self.assertEqual(loaded.entries, {})

    def test_read_staged_unstaged_deleted_and_untracked_declarations(self):
        self.repo.write("A/.ciconfig", declaration("WhereCoreTests"))
        self.repo.write("B/.ciconfig", declaration("WhereTests"))
        self.repo.git("add", "A", "B")
        self.repo.write("A/.ciconfig", declaration("ToolsSnapshotTests"))
        (self.root / "B/.ciconfig").unlink()
        self.repo.write("A/sub/.ciconfig", declaration("WhereTests"))
        result = load_declarations(self.root, ":index", ":worktree", bundles=BUNDLES)
        self.assertEqual(result.consumers("A/sub/guide.md"), BUNDLES)
        self.assertEqual(result.consumers("B/guide.md"), {"WhereTests"})
        with patch("subprocess.check_output", side_effect=AssertionError):
            audit = load_declarations(
                self.root,
                ":worktree",
                bundles=BUNDLES,
                paths=["A/.ciconfig", "B/.ciconfig"],
            )
        self.assertEqual(audit.entries, {"A/.ciconfig": {"ToolsSnapshotTests"}})

    def test_reject_unregistered_duplicate_non_json_or_executable_policy(self):
        for data in (
            b"\xff",
            b'{"version":1,"alsoTests":["WhereTests"],"version":1}',
            b'{"version":true,"alsoTests":["WhereTests"]}',
            b'{"version":2,"alsoTests":["WhereTests"]}',
            b'{"version":1,"alsoTests":["WhereTests"],"alsoSuites":["region:gis"]}',
            b'{"version":2.0,"alsoSuites":["region:gis"]}',
            b'{"version":2,"alsoSuites":[]}',
            b'{"version":2,"alsoSuites":[{}]}',
            b'{"version":2,"alsoSuites":"region:gis"}',
            b'{"version":2,"alsoSuites":["region:gis","region:missing"]}',
            b'{"version":2,"alsoSuites":["region:gis"],"alsoSuites":["region:offline"]}',
            b'{"version":2,"alsoSuites":["region:gis"],"alsoTests":[]}',
            b'{"version":2,"alsoSuites":["region:gis"],"alsoTests":["MissingTests"]}',
            b'{"version":2,"alsoSuites":["region:gis"],"skip":true}',
            b'{"version":1,"alsoTests":[]}',
            b'{"version":1,"alsoTests":[1]}',
            b'{"version":1,"alsoTests":["WhereTests"],"skip":true}',
            b'{"version":1,"alsoTests":"WhereTests"}',
            b"null",
            b"{}",
            declaration("MissingTests").encode(),
            declaration("!WhereTests").encode(),
            declaration("../WhereTests").encode(),
        ):
            with self.subTest(data=data), self.assertRaises(InvalidDeclaration):
                (self.root / ".ciconfig").write_bytes(data)
                load_declarations(self.root, ":worktree", bundles=BUNDLES)
        local = self.root / ".ciconfig"
        local.write_text(declaration("WhereTests"))
        local.chmod(0o755)
        executable = self.repo.commit()
        local.unlink()
        local.symlink_to("README.md")
        link = self.repo.commit()
        local.unlink()
        self.repo.write(".ciconfig/input", "data")
        directory = self.repo.commit()
        for revision in (executable, link, directory, ":worktree"):
            with self.subTest(revision=revision), self.assertRaises(InvalidDeclaration):
                load_declarations(self.root, revision, bundles=BUNDLES)

    def test_linked_parent_cannot_supply_local_configuration(self):
        self.repo.write("Docs/.ciconfig", declaration("WhereTests"))
        self.repo.commit()
        (self.root / "Docs").rename(self.root / "Elsewhere")
        (self.root / "Docs").symlink_to(Path("Elsewhere"))
        with self.assertRaises(InvalidDeclaration):
            load_declarations(self.root, ":worktree", bundles=BUNDLES)

    def test_retired_bundle_in_old_tree_only_needs_full_comparison(self):
        self.repo.write("Docs/.ciconfig", declaration("RetiredTests"))
        base = self.repo.commit()
        self.repo.write("Docs/.ciconfig", declaration("WhereTests"))
        head = self.repo.commit()
        with self.assertRaisesRegex(ValueError, "historical declaration"):
            load_declarations(self.root, base, head, bundles=BUNDLES, historical=base)
        with self.assertRaises(InvalidDeclaration):
            load_declarations(self.root, head, base, bundles=BUNDLES)
