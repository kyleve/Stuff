"""Temporary Git history for CI selection and continuation boundary tests."""

from copy import copy
from pathlib import Path
import shutil
import subprocess
import tempfile

from Tools.repository import repository_root


class GitRepository:
    def __init__(self, root):
        self.root = Path(root)
        self.git("init", "-b", "main")
        self.git("config", "user.name", "CI Test")
        self.git("config", "user.email", "ci@example.test")
        source = repository_root(__file__)
        for name in (
            "CI/ci_actions_evidence",
            "CI/ci_changes",
            "CI/ci_decision",
            "CI/ci_declarations",
            "CI/ci_followup",
            "CI/ci_paths",
            "CI/ci_routing",
            "CI/ci_web_verifier",
            "InstallerKit/Sources/installer_apps",
            "CI/ci_circleci",
            "CI/ci_circleci_policy",
            "CI/ci_merge_validation",
            "CI/ci_native_evidence",
            "CI/ci_nightly",
            "CI/ci_observation",
            "CI/ci_suites",
            "CI/web_selection",
            "CI/web_evidence",
            "CI/tool_consumers",
            "CI/ci_controls",
            "Shared/Sources/circleci_pipeline",
            "repository",
            "Testing/tool_tests",
            "Testing/test_selection",
            "Testing/native_graph",
            "TLA/Sources/tla_check",
            "TLA/Sources/tla_selection",
        ):
            target = self.root / f"Tools/{name}.py"
            target.parent.mkdir(exist_ok=True, parents=True)
            shutil.copyfile(source / f"Tools/{name}.py", target)
        shutil.copyfile(
            source / "Tools/CI/ci-validation-jobs.json",
            self.root / "Tools/CI/ci-validation-jobs.json",
        )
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
