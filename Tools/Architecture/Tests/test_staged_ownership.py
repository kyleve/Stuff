"""Exercise a real, isolated Git index, including the first commit."""

from contextlib import redirect_stderr
import io
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from Tools.Architecture import ownership_rules as rules, staged_ownership


class IndexTests(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(tempfile.TemporaryDirectory())).resolve()
        self.enterContext(
            patch.dict(
                os.environ,
                {
                    "GIT_DIR": str(self.root / ".git"),
                    "GIT_WORK_TREE": str(self.root),
                    "GIT_INDEX_FILE": str(self.root / ".git" / "alternate-index"),
                },
            )
        )
        self.git("init", "-q")
        self.manifest = self.root / "Tests/Project.swift"
        self.manifest.parent.mkdir()
        self.manifest.write_text(
            'unitTests(name: "FruitSnapshotTests", sources: .paths(["//Apple/My Fruit/SnapshotTests/**"])),'
        )
        self.folder = self.root / "Apple/My Fruit/SnapshotTests"
        self.image = self.folder / "__Snapshots__/CardTests/phones/title.png"
        self.image.parent.mkdir(parents=True)
        self.image.touch()
        (self.folder / "OtherTests.swift").touch()
        self.git("add", "Tests", "Apple")
        self.suite = self.folder / "CardTests.swift"

    def git(self, *args):
        return subprocess.check_output(["git", *args], cwd=self.root)

    def check(self, expected, message=""):
        before = self.git("ls-files", "-s", "-z")
        with redirect_stderr(io.StringIO()) as errors:
            passed = staged_ownership.check()
        self.assertEqual(passed, expected, errors.getvalue())
        self.assertIn(message, errors.getvalue())
        self.assertEqual(self.git("ls-files", "-s", "-z"), before)

    def test_only_a_staged_suite_and_manifest_count(self):
        self.suite.touch()
        self.git("add", "-N", self.suite)
        self.check(False, "missing-snapshot-suite")
        self.git("add", self.suite)
        self.suite.unlink()
        valid = self.manifest.read_text()
        self.manifest.write_text(valid.replace("My Fruit", "Other Fruit"))
        self.check(True)
        self.git("add", self.manifest)
        self.manifest.write_text(valid)
        with self.assertRaisesRegex(ValueError, "expected one snapshot root"):
            staged_ownership.check()

    def test_one_staged_exception_cannot_cover_a_sibling_or_outlive_a_fix(self):
        config = self.root / rules.CONFIG
        config.parent.mkdir(parents=True)
        config.write_text(
            json.dumps(
                {
                    "exceptions": [
                        {
                            "path": self.image.relative_to(self.root).as_posix(),
                            "rule": "missing-snapshot-suite",
                            "reason": "Restore missing suite",
                            "issue": "https://linear.app/kve/issue/STU-123",
                        }
                    ]
                }
            )
        )
        self.git("add", config)
        config.unlink()
        self.check(True, "excepted")
        other = self.image.with_name("detail.png")
        other.touch()
        self.git("add", other)
        self.check(False, "detail.png")
        self.suite.touch()
        self.git("add", self.suite)
        self.check(False, "stale")

    def test_a_link_or_unavailable_blob_cannot_supply_a_suite(self):
        self.suite.symlink_to("OtherTests.swift")
        self.git("add", self.suite)
        with self.assertRaisesRegex(ValueError, "CardTests.swift: expected a regular"):
            staged_ownership.check()
        name = str(self.suite.relative_to(self.root))
        missing = "1" * len(self.git("rev-parse", f":{name}").strip())
        self.git("update-index", "--cacheinfo", "100644", missing, name)
        with self.assertRaisesRegex(ValueError, "CardTests.swift: missing"):
            staged_ownership.check()
