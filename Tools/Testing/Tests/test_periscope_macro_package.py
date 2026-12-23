import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.Testing.Sources.periscope_macro_package import MACROS, prepare_package


class MacroPackageTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        for directory in ("Sources", "Tests"):
            (self.root / MACROS / directory).mkdir(parents=True)
        self.manifest = self.root / "Package.swift"
        self.manifest.write_text("let package = Package()\n")
        self.lockfile = self.root / "Package.resolved"
        self.pin = {
            "identity": "swift-syntax",
            "kind": "remoteSourceControl",
            "location": "https://github.com/swiftlang/swift-syntax",
            "state": {"revision": "abcd", "version": "603.0.2"},
        }
        self.write_pins(self.pin, {"identity": "capture-ios"})

    def write_pins(self, *pins):
        self.lockfile.write_text(
            json.dumps({"version": 3, "originHash": "root", "pins": pins})
        )

    def test_follows_root_manifest_and_syntax_revision_only(self):
        original = self.lockfile.read_bytes()
        first = prepare_package(self.root)
        self.assertEqual(original, self.lockfile.read_bytes())
        self.assertEqual(
            {"version": 2, "pins": [self.pin]},
            json.loads((first / "Package.resolved").read_bytes()),
        )
        self.write_pins(self.pin)
        self.assertEqual(first, prepare_package(self.root))
        self.pin["state"]["revision"] = "ef01"
        self.write_pins(self.pin)
        second = prepare_package(self.root)
        self.assertNotEqual(first, second)
        self.assertIn("ef01", (second / "Package.resolved").read_text())
        self.manifest.write_text('let package = Package(name: "New")\n')
        third = prepare_package(self.root)
        self.assertNotEqual(second, third)
        self.assertTrue(
            (third / "Package.swift")
            .read_bytes()
            .startswith(self.manifest.read_bytes())
        )

    def test_sees_edits_additions_and_deletions_without_recreating_the_package(self):
        package = prepare_package(self.root)
        for directory in ("Sources", "Tests"):
            relative = MACROS / directory / "Example.swift"
            source = self.root / relative
            source.write_text("original")
            self.assertTrue((package / relative).samefile(source))
            source.write_text("edited")
            self.assertEqual("edited", (package / relative).read_text())
            source.unlink()
            self.assertFalse((package / relative).exists())
        self.assertEqual(package, prepare_package(self.root))

    def test_refuses_stale_inputs_and_duplicate_pins(self):
        package = prepare_package(self.root)
        (package / "Package.swift").write_text("stale")
        with self.assertRaisesRegex(ValueError, "Unexpected contents"):
            prepare_package(self.root)
        self.write_pins(self.pin, self.pin)
        with self.assertRaisesRegex(ValueError, "Expected one swift-syntax pin"):
            prepare_package(self.root)

    def test_failed_publication_leaves_no_partial_package(self):
        with patch.object(Path, "rename", side_effect=PermissionError):
            with self.assertRaises(PermissionError):
                prepare_package(self.root)
        self.assertEqual(
            [], list((self.root / ".build/periscope-macro-tests").iterdir())
        )
        self.assertTrue(prepare_package(self.root).is_dir())

    def test_competing_runner_can_publish_the_same_package_first(self):
        rename = Path.rename

        def publish_after_competitor(staged, destination):
            with patch.object(Path, "rename", rename):
                self.assertEqual(destination, prepare_package(self.root))
            return rename(staged, destination)

        with patch.object(Path, "rename", publish_after_competitor):
            package = prepare_package(self.root)
        self.assertEqual([package], list(package.parent.iterdir()))
