"""An incomplete scan cannot certify a clean checkout."""

from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from Tools.repository import repository_root


class SymbolScannerTests(unittest.TestCase):
    def test_only_no_matches_counts_as_clean(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            command = shutil.copy(repository_root(__file__) / "sf-symbols", root)
            scanner = root / "rg"
            scanner.write_text('#!/bin/sh\nexit "$SCAN_STATUS"\n')
            scanner.chmod(0o755)
            for status, expected in ((1, 0), (2, 2)):
                with self.subTest(status=status):
                    result = subprocess.run(
                        [command, "--lint"],
                        env={
                            "PATH": f"{root}:/bin:/usr/bin",
                            "SCAN_STATUS": str(status),
                        },
                        text=True,
                        capture_output=True,
                    )
                    self.assertEqual(result.returncode, expected, result.stderr)
                    self.assertEqual("lint passed" in result.stdout, expected == 0)
                    if expected:
                        self.assertIn("scan failed", result.stderr)
