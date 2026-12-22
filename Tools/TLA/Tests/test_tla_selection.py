"""Model selection is independent of SwiftPM and works in sparse checkouts."""

import json
from pathlib import Path
import shutil
import tempfile
import unittest

from Tools.CI.Tests.ci_test_support import GitRepository
from Tools.Tests.model_fixture import write_model
from Tools.TLA.tla_selection import affected_models, validate_models


class ModelSelectionTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="TLA+ ü ")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.spec = write_model(self.root, "Lifecycle")
        self.manifest = self.spec / "manifest.json"
        self.module = "Where/Specifications/Lifecycle/Lifecycle.tla"

    def test_local_models_are_independent_and_reasons_are_sorted(self):
        write_model(self.root, "Another")
        config = "Where/Specifications/Lifecycle/Current.cfg"
        changed = {
            self.module: True,
            "Where/Specifications/Another/README.md": True,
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
            "Tools/TLA/tla_check.py",
            "tla-check",
            "Tools/TLA/tla_selection.py",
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

    def test_cross_concern_move_preserves_both_owners_and_reports_removal(self):
        write_model(self.root, "New")
        old = "Where/Specifications/Lifecycle/Extra.cfg"
        new = "Where/Specifications/New/Extra.cfg"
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
                path = f"Where/Specifications/{name}/manifest.json"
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
