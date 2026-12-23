"""Model selection is independent of SwiftPM and works in sparse checkouts."""

import json
from pathlib import Path
import shutil
import tempfile
import unittest
from unittest.mock import patch

from Tools.Tests.Support.git_repository import GitRepository
from Tools.Tests.Support.model_fixture import write_model
from Tools.TLA.Manifest.Sources.tla_selection import (
    affected_models,
    validate_models,
    ModelValidation,
)
from Tools.repository import Tree


class ModelSelectionTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="TLA+ ü ")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve()
        self.spec = write_model(self.root, "Lifecycle")
        self.manifest = self.spec / "manifest.json"
        self.module = "Specifications/Where/Lifecycle/Lifecycle.tla"

    def test_local_models_are_independent_and_reasons_are_sorted(self):
        write_model(self.root, "Another")
        config = "Specifications/Where/Lifecycle/Current.cfg"
        changed = {
            self.module: True,
            "Specifications/Where/Another/README.md": True,
            "Where/WhereCore/Sources/Whatever.swift": True,
            "Package.swift": True,
            config: True,
        }
        self.assertEqual(
            ({"Lifecycle": [config, self.module]}, ""),
            affected_models(self.root, None, changed),
        )

    def test_shared_checker_and_unknown_range_require_the_complete_inventory(self):
        write_model(self.root, "Another")
        for path in (
            "Tools/TLA/Sources/tla_check.py",
            "tla-check",
            "Tools/TLA/Sources/tla_selection.py",
            "Tools/TLA/Manifest/Sources/tla_manifest.py",
            "Tools/TLA/Manifest/Sources/tla_selection.py",
        ):
            with self.subTest(path=path):
                self.assertEqual(
                    ({"Another": [path], "Lifecycle": [path]}, ""),
                    affected_models(self.root, None, {path: False}),
                )
        names, _ = affected_models(self.root, None, {}, full=True)
        self.assertEqual(["Another", "Lifecycle"], list(names))
        self.manifest.unlink()
        with self.assertRaisesRegex(ValueError, "Missing .*manifest"):
            affected_models(self.root, None, {}, full=True)
        shutil.rmtree(self.spec.parent)
        with self.assertRaisesRegex(ValueError, "No models found"):
            affected_models(self.root, None, {}, full=True)

    def test_helper_module_selects_its_whole_concern_in_both_layouts(self):
        write_model(self.root, "Another")
        (self.spec / "LocalHelper.tla").write_text("---- MODULE LocalHelper ----\n====")
        repo = GitRepository(self.root)
        self.assertFalse((self.root / "Tools/CI").exists())
        self.assertFalse((self.root / ".circleci").exists())
        legacy = self.root / "Where/Specifications"
        legacy.parent.mkdir()
        self.spec.parent.rename(legacy)
        previous = repo.commit()
        for revision, prefix in (
            (repo.base, "Specifications/Where"),
            (previous, "Where/Specifications"),
        ):
            with self.subTest(prefix=prefix):
                helper = f"{prefix}/Lifecycle/LocalHelper.tla"
                self.assertEqual(
                    ({"Lifecycle": [helper]}, ""),
                    affected_models(self.root, revision, {helper: True}),
                )

        for version in (":index", ":worktree"):
            captured = ModelValidation().tree_inputs(
                self.root, Tree(self.root, version, {})
            )
            self.assertEqual(captured.prefix, "Where/Specifications/")
            captured.check("Lifecycle")
        write_model(self.root, "Third")
        repo.git("add", "Specifications")
        for version in (":index", ":worktree"):
            with self.assertRaisesRegex(ValueError, "Ambiguous"):
                ModelValidation().tree_inputs(self.root, Tree(self.root, version, {}))

    def test_cross_concern_move_preserves_both_owners_and_reports_removal(self):
        write_model(self.root, "New")
        old = "Specifications/Where/Lifecycle/Extra.cfg"
        new = "Specifications/Where/New/Extra.cfg"
        (self.root / new).write_text("New location")
        changed = {old: True, new: True}
        self.assertEqual(
            ({"Lifecycle": [old], "New": [new]}, ""),
            affected_models(self.root, None, changed),
        )
        shutil.rmtree(self.spec)
        names, fallback = affected_models(self.root, None, changed)
        self.assertEqual({"New": [new]}, names)
        self.assertIn("Removed model: Lifecycle", fallback)

    def test_replacing_a_link_with_a_file_keeps_work_and_widens(self):
        names, fallback = affected_models(self.root, None, {self.module: False})
        self.assertEqual(["Lifecycle"], list(names))
        self.assertIn("Unsafe", fallback)

    def test_invalid_manifests_and_missing_or_escaping_inputs_are_rejected(self):
        for content in ("[", "{}", "null", '{"cases":[]}'):
            with self.subTest(content=content):
                self.manifest.write_text(content)
                with self.assertRaisesRegex(ValueError, "Invalid .*manifest"):
                    affected_models(self.root, None, {self.module: True})
        for key, value in (
            ("module", "../Other/Other.tla"),
            ("config", "missing.cfg"),
            ("name", "../../elsewhere"),
        ):
            with self.subTest(key=key):
                write_model(self.root, "Lifecycle")
                data = json.loads(self.manifest.read_text())
                target = data if key == "module" else data["cases"][0]
                target[key] = value
                self.manifest.write_text(json.dumps(data))
                with self.assertRaisesRegex(ValueError, "manifest"):
                    affected_models(self.root, None, {self.module: True})

    def test_unsafe_unchanged_sibling_cannot_be_copied_by_the_checker(self):
        for child in ("README.md", "Extra.cfg", "nested", "manifest.json"):
            with self.subTest(child=child):
                path = self.spec / child
                path.unlink(missing_ok=True)
                path.symlink_to(self.root)
                with self.assertRaisesRegex(ValueError, "Unsafe model input"):
                    affected_models(self.root, None, {self.module: True})
                path.unlink()
        write_model(self.root, "Lifecycle")
        (self.spec / "Current.cfg").chmod(0o755)
        with self.assertRaisesRegex(ValueError, "Unsafe model input"):
            affected_models(self.root, None, {self.module: True})

    def test_unsafe_directory_or_concern_name_is_never_a_checker_argument(self):
        for name in ("--list", "Run\ninject", "Run other"):
            with self.subTest(name=name):
                write_model(self.root, name)
                path = f"Specifications/Where/{name}/manifest.json"
                with self.assertRaisesRegex(ValueError, "Unsafe model name"):
                    affected_models(self.root, None, {path: True})
        for directory in (self.spec, self.spec.parent, self.spec.parent.parent):
            with self.subTest(directory=directory):
                shutil.rmtree(directory)
                directory.symlink_to(self.root)
                with self.assertRaisesRegex(ValueError, "Unsafe model"):
                    affected_models(self.root, None, {self.module: True})

    def test_pinned_history_and_actual_execution_use_their_own_files(self):
        repo = GitRepository(self.root)
        safe_head = repo.base
        (self.spec / "README.md").symlink_to("../../../app.py")
        unsafe_head = repo.commit()
        with self.assertRaisesRegex(ValueError, "Unsafe model input"):
            validate_models(self.root, ["Lifecycle"])
        repo.git("sparse-checkout", "set", "Tools")
        self.assertFalse(self.spec.exists())
        self.assertEqual(
            ({"Lifecycle": [self.module]}, ""),
            affected_models(self.root, safe_head, {self.module: True}),
        )
        with self.assertRaisesRegex(ValueError, "Unsafe model input"):
            affected_models(self.root, unsafe_head, {self.module: True})
        with self.assertRaisesRegex(ValueError, "Missing"):
            validate_models(self.root, ["Lifecycle"])

    def test_recheck_shares_only_the_verified_git_tree(self):
        from Tools.CI.Sources.ci_inventory import Inventory
        from Tools.TLA.Manifest.Sources import tla_selection

        repo = GitRepository(self.root)
        good = repo.base
        tree = repo.git("rev-parse", "HEAD^{tree}")
        inventory = Inventory(self.root)
        validate_models(self.root, ["Lifecycle"], validation=inventory.models)
        # The manifest is unchanged. A different tree may lack one of its inputs.
        (self.spec / "Current.cfg").unlink()
        broken = repo.commit()
        repo.git("replace", broken, good)
        with patch.object(
            tla_selection, "parse_manifest", wraps=tla_selection.parse_manifest
        ) as parse:
            selected, _ = affected_models(
                self.root, good, {self.module: True}, validation=inventory.models
            )
            self.assertEqual(list(selected), ["Lifecycle"])
            validate_models(self.root, selected, tree, validation=inventory.models)
            self.assertEqual(parse.call_count, 1)
            validate_models(
                self.root, selected, tree, validation=Inventory(self.root).models
            )
            self.assertEqual(parse.call_count, 2)
        for revision in (broken, None):
            with (
                self.subTest(revision=revision),
                self.assertRaisesRegex(ValueError, "missing config"),
            ):
                validate_models(
                    self.root, selected, revision, validation=inventory.models
                )

    def test_pinned_move_reads_both_inventories_without_the_worktree(self):
        write_model(self.root, "Unchanged")
        legacy = self.root / "Where/Specifications"
        legacy.parent.mkdir()
        self.spec.parent.rename(legacy)
        repo = GitRepository(self.root)
        legacy.rename(self.spec.parent)
        moved = repo.commit()
        repo.git("sparse-checkout", "set", "Tools")
        self.assertFalse(self.spec.exists())
        old = "Where/Specifications/Lifecycle/Lifecycle.tla"
        self.assertEqual(
            ({"Lifecycle": [old]}, ""),
            affected_models(self.root, repo.base, {old: True}),
        )
        names, fallback = affected_models(
            self.root, moved, {old: True, self.module: True}, base=repo.base
        )
        self.assertEqual(sorted([self.module, old]), names["Lifecycle"])
        self.assertIn("Unchanged", names)
        self.assertIn("root moved", fallback)
        self.assertEqual(
            ({"Lifecycle": [self.module]}, ""),
            affected_models(self.root, moved, {self.module: True}),
        )

    def test_deleted_inputs_widen_to_every_survivor_and_empty_inventory_fails(self):
        write_model(self.root, "Unchanged")
        extra = self.spec / "Extra.cfg"
        extra.write_text("SPECIFICATION Spec")
        repo = GitRepository(self.root)
        extra.unlink()
        deleted = repo.commit()
        selected, fallback = affected_models(
            self.root,
            deleted,
            {extra.relative_to(self.root).as_posix(): True},
            base=repo.base,
        )
        self.assertEqual(["Lifecycle", "Unchanged"], list(selected))
        self.assertIn("Removed model input", fallback)
        shutil.rmtree(self.spec.parent)
        empty = repo.commit()
        for revision in (empty, None):
            with (
                self.subTest(revision=revision),
                self.assertRaisesRegex(ValueError, "No models found"),
            ):
                affected_models(self.root, revision, {self.module: True}, base=deleted)

    def test_ambiguous_or_unsafe_layout_cannot_be_resolved_using_local_files(self):
        legacy = self.root / "Where/Specifications"
        shutil.copytree(self.spec.parent, legacy)
        repo = GitRepository(self.root)
        with self.assertRaisesRegex(ValueError, "Ambiguous"):
            affected_models(self.root, None, {self.module: True})
        shutil.rmtree(legacy)
        legacy.symlink_to(self.spec.parent)
        unsafe_root = repo.commit()
        legacy.unlink()
        legacy.parent.rmdir()
        legacy.parent.symlink_to(self.root)
        unsafe_parent = repo.commit()
        legacy.parent.unlink()
        current = repo.commit()
        for revision, message in (
            (repo.base, "Ambiguous"),
            (unsafe_root, "Unsafe model directory"),
            (unsafe_parent, "Unsafe model directory"),
        ):
            with self.subTest(revision=revision):
                with self.assertRaisesRegex(ValueError, message):
                    affected_models(self.root, revision, {self.module: True})
                with self.assertRaisesRegex(ValueError, message):
                    affected_models(
                        self.root, current, {self.module: True}, base=revision
                    )
