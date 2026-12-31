"""Identity and Swift checks shared by setup, the builder and verification."""

from contextlib import contextmanager
import hashlib
import json
import os
import subprocess
import sys

from Tools.repository import repository_root


ROOT = repository_root(__file__)


def canonical(value):
    return json.dumps(
        value, sort_keys=True, separators=(",", ":"), allow_nan=False
    ).encode()


def digest(value):
    return hashlib.sha256(canonical(value)).hexdigest()


def git(root, *args, timeout=None):
    return subprocess.check_output(
        ["git", "--no-replace-objects", *args],
        cwd=root,
        text=True,
        env=dict(os.environ, GIT_LFS_SKIP_SMUDGE="1"),
        timeout=timeout,
    )


@contextmanager
def unchanged_checkout(root, revision):
    """Never attribute an export from different sources or pins to this revision."""

    def verify():
        if git(root, "rev-parse", "HEAD").strip() != revision or git(
            root, "status", "--porcelain", "--untracked-files=no"
        ):
            raise ValueError(
                f"Checkout or resolved pins changed while reading {revision}"
            )

    verify()
    try:
        yield
    finally:
        # A recoverable graph error must not hide a pin changed by installation.
        verify()


def recheck_refs(root, request):
    if request["event"] != "pull_request":
        return
    branch = f"refs/pull/{request['pr']}"
    expected = {
        "refs/heads/main": request["base"],
        f"{branch}/head": request["head"],
        f"{branch}/merge": request["merge"],
    }
    remote = git(root, "ls-remote", "--refs", "origin", *expected, timeout=30)
    if {
        ref: sha for sha, ref in (line.split() for line in remote.splitlines())
    } != expected:
        raise ValueError("Main or the proposed PR merge moved. Run a fresh pipeline")


def check_swift(root):
    commands = {
        "layout": [sys.executable, "-B", "-m", "Tools.Architecture.swift_layout_lint"],
        "implicit": [
            "mise",
            "exec",
            "--",
            "tuist",
            "inspect",
            "dependencies",
            "--only",
            "implicit",
        ],
    }
    for command in commands.values():
        subprocess.run(
            command,
            cwd=root,
            env=dict(os.environ, MISE_TRUSTED_CONFIG_PATHS=str(root)),
            check=True,
        )
    return list(commands)
