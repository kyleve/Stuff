"""The Fastlane job still needs the package check when its file is deleted."""

from pathlib import Path
import subprocess
import tempfile
import unittest

from Tools.InstallerKit.fastlane_tests import discover


class FastlaneDiscoveryTests(unittest.TestCase):
    def test_new_test_cannot_replace_a_required_suite(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary).resolve()
            subprocess.run(["git", "init", "-q"], cwd=root, check=True)
            tests = root / "Tools/InstallerKit/Fastlane/test"
            tests.mkdir(parents=True)
            for suite in ("checkout", "imports", "package", "signing_workflow"):
                (tests / f"{suite}_test.rb").touch()
            extra = tests / "new_test.rb"
            extra.touch()
            self.assertIn(str(extra.relative_to(root)), discover(root))

            (tests / "package_test.rb").unlink()
            with self.assertRaisesRegex(ValueError, "package_test.rb"):
                discover(root)
