from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

from Tools.Icons.Sources.app_catalog import catalog, icon_resources


class AppCatalogTests(unittest.TestCase):
    def test_composer_resources_are_discoverable_without_allowing_picker_mutations(
        self,
    ):
        with TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            (root / "Apps").mkdir()
            (root / "Apps/Project.swift").write_text(
                '.target(name: "Sample", product: .app, resources: ['
                '.glob(pattern: "//Art/*.icon/icon.json")])'
            )
            paths = [Path("Art/Day.icon"), Path("Art/Night.icon")]
            for path in paths:
                (root / path).mkdir(parents=True)
                (root / path / "icon.json").touch()
            self.assertEqual(icon_resources(root, "Sample"), paths)
            with self.assertRaisesRegex(ValueError, "Expected one"):
                catalog(root, "Sample")

    def test_catalog_follows_only_the_targets_resources(self):
        with TemporaryDirectory() as directory:
            root = Path(directory).resolve()
            (root / "Apps").mkdir()
            (root / "Apps/Project.swift").write_text(
                '.target(name: "Sample", product: .app, resources: ['
                '.glob(pattern: "//Apple/Apps/Sample/App/Artwork/**")])'
            )
            base = Path("Apple/Apps/Sample/App")
            path = base / "Artwork/Assets.xcassets"
            for folder in (base / "Other/Also.xcassets", path):
                (root / folder / "AppIcon.appiconset").mkdir(parents=True)
            self.assertEqual(catalog(root, "Sample"), str(path))
            with self.assertRaisesRegex(ValueError, "No app target"):
                catalog(root, "Missing")
            (root / path.parent / "Second.xcassets/AppIcon.appiconset").mkdir(
                parents=True
            )
            with self.assertRaisesRegex(ValueError, "Expected one"):
                catalog(root, "Sample")
