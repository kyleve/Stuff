"""Exercise the locked lint command in miniature Git checkouts."""

import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

from Tools.repository import repository_root


CHECKER = "Tools/Architecture/python_imports.py"


class PythonImportTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="import rules ")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        # Even in another working directory, Git can still use the caller's
        # index. Keep both the mutations and the lint inventory in this repo.
        self.env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
        self.env["COLUMNS"] = "160"  # Keep long package names on one line.
        self.git("init", "-q")
        checkout = repository_root(__file__)
        for path in (
            "package.json",
            ".importlinter",
            "Tools/repository.py",
            CHECKER,
            CHECKER + ".lock",
        ):
            target = self.root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(checkout / path, target)

    def git(self, *args):
        subprocess.run(["git", *args], cwd=self.root, env=self.env, check=True)

    def write(self, path, source=""):
        target = self.root / path
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(source)
        return target

    def lint(self, *, failure=None):
        result = subprocess.run(
            ["npm", "run", "--silent", "lint:imports"],
            cwd=self.root,
            env=self.env,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
        )
        if failure is None:
            self.assertEqual(result.returncode, 0, result.stdout)
        else:
            self.assertNotEqual(result.returncode, 0, result.stdout)
            self.assertIn(failure, result.stdout)
        return result.stdout

    def test_launchers_and_installer_helpers_must_keep_one_direction_at_any_depth(self):
        for depth in (0, 12):
            with self.subTest(depth=depth):
                package = "Tools" + ".sub" * depth
                base = package.replace(".", "/")
                self.write(f"{base}/InstallerKit/Examples/site.py")
                launcher = self.write(f"{base}/Tests/Fixtures/launcher.py")
                helper = self.write(f"{base}/InstallerKit/Tests/helper.py")
                forward = f"import {package}.InstallerKit.Examples.site"
                launcher.write_text(forward)
                self.lint()

                # The imports go through different files. Only the packages cycle.
                helper.write_text(f"import {package}.Tests.Fixtures.launcher")
                report = self.lint(failure=f"No cycles are allowed in {package}.")
                self.assertIn(".InstallerKit", report)
                self.assertIn(".Tests", report)

                launcher.write_text("")
                self.lint()
                helper.write_text("")
                launcher.write_text(forward)
                self.lint()

    def test_implementation_cannot_import_its_own_public_reexport(self):
        self.write("Tools/Reader/__init__.py", "from ._ipa import read")
        implementation = self.write("Tools/Reader/_ipa.py", "def read(): pass")
        self.lint()
        implementation.write_text("from Tools.Reader import read")
        report = self.lint(failure="Python module cycle:")
        self.assertIn("Tools.Reader._ipa", report)
        implementation.write_text("def read(): pass")
        self.lint()

    def test_self_import(self):
        module = self.write("Tools/loop.py", "import Tools.loop")
        self.lint(failure="Tools.loop -> Tools.loop")
        module.write_text("")
        self.lint()

    def test_cycle_report_follows_imports(self):
        self.write("Tools/a.py", "import Tools.b")
        self.write("Tools/b.py", "import Tools.c")
        third = self.write("Tools/c.py", "import Tools.a")
        report = self.lint(failure="Python module cycle:")
        self.assertIn(
            report.split("Python module cycle: ")[1].splitlines()[0],
            (
                "Tools.a -> Tools.b -> Tools.c -> Tools.a",
                "Tools.b -> Tools.c -> Tools.a -> Tools.b",
                "Tools.c -> Tools.a -> Tools.b -> Tools.c",
            ),
        )
        third.write_text("")
        self.lint()

    def test_regular_package_can_hide_tracked_and_untracked_sources(self):
        marker = self.write("Tools/Owner/__init__.py")
        path = "Tools/Owner/Tests/hidden.py"
        self.write(path)
        self.lint(failure=f"missing from import graph:\n{path}")
        self.git("add", path)
        self.lint(failure=f"missing from import graph:\n{path}")
        marker.unlink()
        self.lint()

    def test_namespace_cannot_stand_in_for_a_skipped_dotted_filename(self):
        self.write("Tools/Owner/Tests/helper.py")
        dotted = self.write("Tools/Owner.Tests.py")
        self.lint(failure="Ambiguous Python module path: Tools/Owner.Tests.py")
        dotted.rename(self.root / "Tools/owner_tests.py")
        self.lint()

    def test_missing_tracked_source_requires_staging_the_deletion(self):
        path = "Tools/old.py"
        source = self.write(path)
        self.git("add", path)
        source.unlink()
        self.lint(failure=f"Missing or linked Python source: {path}")
        self.git("add", "-u", path)
        self.lint()

    def test_module_and_package_with_the_same_name(self):
        self.write("Tools/reader.py")
        marker = self.write("Tools/reader/__init__.py")
        report = self.lint(failure="Duplicate module Tools.reader")
        self.assertIn("Tools/reader.py", report)
        self.assertIn("Tools/reader/__init__.py", report)
        marker.unlink()
        self.lint()

    def test_empty_inventory(self):
        ignore = self.write(".gitignore", "*.py")
        self.lint(failure="No Python sources found under Tools")
        ignore.unlink()
        self.lint()

    def test_lint_rejects_missing_and_outdated_locks_without_writing_them(self):
        lock = self.root / (CHECKER + ".lock")
        original = lock.read_bytes()
        lock.unlink()
        self.lint(failure="Unable to find lockfile")
        self.assertFalse(lock.exists())
        lock.write_bytes(original)

        script = self.root / CHECKER
        source = script.read_text()
        script.write_text(
            re.sub(r"(?m)^# dependencies = .*$", "# dependencies = []", source)
        )
        self.lint(failure="needs to be updated")
        self.assertEqual(lock.read_bytes(), original)
        script.write_text(source)
        self.lint()
