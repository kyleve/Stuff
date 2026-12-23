"""Temporary Git history for CI selection and continuation boundary tests."""

from copy import copy
from pathlib import Path
import shutil
import subprocess
import tempfile

from Tools.Tests.Support.checkout import copy_inputs


class GitRepository:
    def __init__(self, root):
        self.root = Path(root)
        self.git("init", "-b", "main")
        # Background maintenance can still be writing objects when the
        # test removes its temporary Git directory.
        self.git("config", "maintenance.auto", "false")
        self.git("config", "user.name", "CI Test")
        self.git("config", "user.email", "ci@example.test")
        copy_inputs(__file__, self.root)
        self.write(".circleci/continue.yml", "version: 2.1\n")
        self.write("Apple/Apps/MrReview/Tools/test.rb", "# host suite\n")
        self.write("README.md", "Original documentation\n")
        self.write("app.py", "original = True\n")
        self.base = self.commit()
        self.git("switch", "-c", "topic")

    def copy_for(self, case):
        """Give a test its own branches, index and working tree from a prepared history."""
        temporary = tempfile.TemporaryDirectory(prefix="CI copy ü ")
        case.addCleanup(temporary.cleanup)
        repo = copy(self)
        repo.root = Path(temporary.name)
        shutil.copytree(self.root, repo.root, symlinks=True, dirs_exist_ok=True)
        return repo

    def git(self, *args):
        return subprocess.check_output(
            [
                "git",
                "-c",
                "core.hooksPath=/dev/null",
                "-c",
                "commit.gpgsign=false",
                *args,
            ],
            cwd=self.root,
            stderr=subprocess.PIPE,
            text=True,
        ).strip()

    def write(self, name, content):
        path = self.root / name
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content)

    def commit(self):
        self.git("add", "--all")
        self.git("commit", "--quiet", "-m", "Fixture commit")
        return self.git("rev-parse", "HEAD")
