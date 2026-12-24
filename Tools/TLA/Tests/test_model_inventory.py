"""Validate model inputs before the checker copies a concern or launches TLC."""

import json
from pathlib import Path
import shutil
import tempfile
import unittest

from Tools.TLA.Tests.Support.model_fixture import write_model
from Tools.TLA.model_inventory import validate_models


class ModelInventoryTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="TLA+ ü ")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.spec = write_model(self.root, "Lifecycle")
        self.manifest = self.spec / "manifest.json"

    def test_list_validates_every_concern_but_named_checks_only_need_their_inputs(self):
        other = write_model(self.root, "Backup")
        self.assertEqual(validate_models(self.root, []), ["Backup", "Lifecycle"])
        (other / "Current.cfg").unlink()
        self.assertEqual(validate_models(self.root, ["Lifecycle"]), ["Lifecycle"])
        with self.assertRaisesRegex(ValueError, "missing config"):
            validate_models(self.root, [])

    def test_empty_or_ambiguous_inventory_fails(self):
        shutil.rmtree(self.spec)
        with self.assertRaisesRegex(ValueError, "No specs"):
            validate_models(self.root, [])
        (self.root / "Where/Specifications").mkdir(parents=True)
        with self.assertRaisesRegex(ValueError, "Ambiguous"):
            validate_models(self.root, [])

    def test_invalid_manifests_and_missing_or_escaping_inputs_are_rejected(self):
        for content in ("[", "{}", "null", '{"cases":[]}'):
            with self.subTest(content=content):
                self.manifest.write_text(content)
                with self.assertRaisesRegex(ValueError, "Invalid .*manifest"):
                    validate_models(self.root, [])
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
                    validate_models(self.root, [])

    def test_unsafe_unchanged_sibling_cannot_be_copied_by_the_checker(self):
        for child in ("README.md", "Extra.cfg", "nested", "manifest.json"):
            with self.subTest(child=child):
                path = self.spec / child
                path.unlink(missing_ok=True)
                path.symlink_to(self.root)
                with self.assertRaisesRegex(ValueError, "Unsafe model input"):
                    validate_models(self.root, [])
                path.unlink()
        write_model(self.root, "Lifecycle")
        (self.spec / "Current.cfg").chmod(0o755)
        with self.assertRaisesRegex(ValueError, "Unsafe model input"):
            validate_models(self.root, [])

    def test_unsafe_directory_or_concern_name_is_never_a_checker_argument(self):
        for name in ("--list", "Run\ninject", "Run other"):
            with self.subTest(name=name):
                write_model(self.root, name)
                with self.assertRaisesRegex(ValueError, "Unsafe model name"):
                    validate_models(self.root, [name])
        for directory in (self.spec, self.spec.parent, self.spec.parent.parent):
            with self.subTest(directory=directory):
                shutil.rmtree(directory)
                directory.symlink_to(self.root)
                with self.assertRaisesRegex(ValueError, "Unsafe model"):
                    validate_models(self.root, [])
