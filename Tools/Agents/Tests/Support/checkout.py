"""Disposable checkouts with real Git semantics and only local fetches."""

import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from Tools.repository import repository_root

REPOSITORY = repository_root(__file__)


def write(path, content):
    path.parent.mkdir(parents=True, exist_ok=True)
    if isinstance(content, bytes):
        path.write_bytes(content)
    else:
        path.write_text(content, encoding="utf-8")
    return path


def skill(directory, name, body=""):
    return write(
        directory / name / "SKILL.md",
        f"---\nname: {name}\ndescription: Example\n---\n{body}",
    )


class AgentCheckout(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="skills ü ")
        self.addCleanup(temporary.cleanup)
        self.base = Path(temporary.name).resolve()
        self.root = self.base / "checkout"
        self.skills = self.root / ".agents/skills"
        self.links = self.root / ".claude/skills"
        self.manifest = self.root / ".agents/external-skills.json"
        self.remotes = self.base / "remotes"
        self.env = {
            "PATH": os.environ["PATH"],
            "HOME": str(self.base),
            "GIT_CONFIG_NOSYSTEM": "1",
            "GIT_ALLOW_PROTOCOL": "file",
            "GIT_CONFIG_COUNT": "1",
            "GIT_CONFIG_KEY_0": f"url.{self.remotes.as_uri()}/.insteadOf",
            "GIT_CONFIG_VALUE_0": "https://github.com/",
        }
        self.root.mkdir()
        self.git("init", "-q")
        write(self.root / "AGENTS.md", "# Root\n")
        write(
            self.root / ".gitignore",
            ".venv/\n.claude/skills/\nCLAUDE.md\nnode_modules/\n",
        )
        for name in (
            "sync-agents",
            ".mise.toml",
            "Tools/repository.py",
            "Tools/identifiers.py",
            "Tools/file_transaction.py",
            "Tools/Python/pyproject.toml",
            "Tools/Python/uv.lock",
            "Tools/Python/*.py",
            "Tools/Agents/*.py",
        ):
            for path in REPOSITORY.glob(name):
                target = self.root / path.relative_to(REPOSITORY)
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(path, target)
        self.venv = self.root / "Tools/Python/.venv"
        shutil.copytree(REPOSITORY / "Tools/Python/.venv", self.venv, symlinks=True)

    def git(self, *args, cwd=None):
        return subprocess.run(
            ["git", *args],
            cwd=cwd or self.root,
            env=self.env,
            check=True,
            capture_output=True,
            text=True,
        ).stdout.strip()

    def commit(self, directory):
        self.git("add", "-A", cwd=directory)
        self.git(
            "-c",
            "user.name=Fixture",
            "-c",
            "user.email=fixture@example.org",
            "commit",
            "-qm",
            "fixture",
            cwd=directory,
        )
        return self.git("rev-parse", "HEAD", cwd=directory)

    def upstream(self, name, body="upstream"):
        directory = self.remotes / f"owner/{name}.git"
        skill(directory, name, body)
        self.git("init", "-q", cwd=directory)
        pin = {"repo": f"owner/{name}", "path": name, "ref": self.commit(directory)}
        return directory, pin

    def pins(self, **pins):
        write(self.manifest, json.dumps(pins))

    def command(self, *args, error=None):
        result = subprocess.run(
            [self.root / "sync-agents", *args],
            cwd=self.base,
            env=self.env,
            capture_output=True,
            text=True,
        )
        self.assertEqual(
            result.returncode, 1 if error else 0, result.stdout + result.stderr
        )
        if error:
            self.assertIn(error, result.stderr)
        return result
