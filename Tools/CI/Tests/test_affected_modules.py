"""Independent reader controls. No selection result can prove a reader ran."""

import json
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest

from Tools.CI.Requirements.Sources.ci_affected import AffectedModules
from Tools.CI.Sources.ci_inventory import Inventory
from Tools.Tests.Support.isolated import export_group
from Tools.repository import repository_root


class ReaderControls(unittest.TestCase):
    def test_repository_readers_have_evidence_before_fallback(self):
        # Source literals in a test can themselves look like reads to the live
        # scanner. Keep examples as data, independent of the owner's actual lists.
        cases = json.loads(
            (Path(__file__).with_name("Fixtures") / "reader_cases.json").read_text()
        )
        resolver = AffectedModules(
            Inventory(repository_root(__file__)), {"worktree": ":worktree"}, "worktree"
        )
        self.assertFalse(resolver.violations)
        for row in cases["readers"]:
            suite = row["suite"]
            for path in row["paths"]:
                with self.subTest(path=path, suite=suite):
                    result = resolver.select([path])
                    routes = [
                        result.reasons[path].get(suite, ()),
                        *result.also.get(path, {}).get(suite, []),
                    ]
                    sources = {
                        Path(edge["source"]).name for route in routes for edge in route
                    }
                    self.assertIn(row["via"], sources)
        for path, expected in cases["exact"].items():
            with self.subTest(path=path):
                result = resolver.select([path])
                self.assertEqual(result.suites(path), set(expected))
                if expected == ["group:Reports"]:
                    self.assertFalse(
                        result.widen.get("tools") or result.widen.get("full")
                    )
        # Both unit tests and snapshots consume the catalog. Only the rendered
        # pages use the artwork from the application registry.
        self.assertTrue(resolver.runnable.artwork)
        for site in resolver.sites.values():
            manifest = site["path"] + "/package.json"
            self.assertIn("group:CI", resolver.select([manifest]).suites(manifest))
            if "test:browser" in site["scripts"]:
                config = site["path"] + "/playwright.config.ts"
                self.assertIn("group:CI", resolver.select([config]).suites(config))
        for path in resolver.runnable.artwork:
            result = resolver.select([path])
            self.assertTrue(
                {"group:InstallerKit", "group:Pages", "ToolsSnapshotTests"}
                <= result.suites(path)
            )
            self.assertNotIn("site:stuff-installer-site", result.suites(path))

    def test_same_read_with_and_without_a_loop_needs_the_actual_input(self):
        # Use a fictional group. A real repository path here could itself
        # become a dependency under the current selector.
        private = "Tools/Ledger/Tests/test_example.py"
        shared = "Tools/Tests/Support/example.py"
        for target in (private, shared):
            for body in (
                f"assert Path({target!r}).read_bytes()",
                f"for name in ({target!r},):\n    assert Path(name).read_bytes()",
            ):
                with self.subTest(body=body), TemporaryDirectory() as folder:
                    root = Path(folder)
                    source = root / target
                    source.parent.mkdir(parents=True)
                    source.write_text("# expected data\n")
                    reader = root / "Tools/Consumer/Tests/test_reader.py"
                    reader.parent.mkdir(parents=True)
                    reader.write_text("from pathlib import Path\n" + body + "\n")

                    def run(checkout):
                        return subprocess.run(
                            [sys.executable, "-I", "-B", str(reader.relative_to(root))],
                            cwd=checkout,
                            capture_output=True,
                            text=True,
                        )

                    self.assertEqual(run(root).returncode, 0)
                    source.write_bytes(b"")
                    self.assertIn("AssertionError", run(root).stderr)
                    source.write_text("# expected data\n")
                    subprocess.run(["git", "init", "-q"], cwd=root, check=True)
                    subprocess.run(["git", "add", "Tools"], cwd=root, check=True)
                    isolated = root / "isolated"
                    export_group(root, "Consumer", isolated)
                    result = run(isolated)
                    if target == private:
                        self.assertIn("FileNotFoundError", result.stderr)
                    else:
                        self.assertEqual(result.returncode, 0, result.stderr)
