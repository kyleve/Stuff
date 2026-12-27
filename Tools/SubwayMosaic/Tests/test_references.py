"""The editor needs real tracked PNG files before a rendering comparison."""

from pathlib import Path
import subprocess
import tempfile
import unittest

from Tools.SubwayMosaic.references import check_references
from Tools.Testing.png_fixture import png_fixture


class ReferenceTests(unittest.TestCase):
    def test_only_tracked_regular_png_files_count(self):
        with tempfile.TemporaryDirectory() as work:
            root = Path(work).resolve()
            subprocess.run(["git", "init", "-q"], cwd=root, check=True)
            source = root / "Web/SubwayMosaic/tests/browser/__Snapshots__/tile.png"
            source.parent.mkdir(parents=True)
            source.write_bytes(png_fixture(1, 1))
            with self.assertRaisesRegex(ValueError, "No tracked"):
                check_references(root)
            subprocess.run(["git", "add", "-f", source], cwd=root, check=True)
            check_references(root)
            other = root / "other.png"
            source.rename(other)
            with self.assertRaisesRegex(ValueError, "Missing regular.*tile.png"):
                check_references(root)
            source.symlink_to(other)
            with self.assertRaisesRegex(ValueError, "Missing regular.*tile.png"):
                check_references(root)
            source.unlink()
            source.write_text("version https://git-lfs.github.com/spec/v1\n")
            with self.assertRaisesRegex(ValueError, "Expected a PNG.*tile.png"):
                check_references(root)
