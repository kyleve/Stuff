"""Compare source revisions for the installer, including intervening commits."""

import subprocess
from typing import Optional


def changes_since(base: Optional[str], sha: str, run=subprocess.run):
    """Keep all incoming commits and mark rebases or unavailable ancestry explicitly."""
    if base is None:
        return {"baseSHA": None, "historyChanged": False, "commits": []}
    available = (
        run(
            ["git", "cat-file", "-e", f"{base}^{{commit}}"], capture_output=True
        ).returncode
        == 0
    )
    if not available:
        available = (
            run(["git", "fetch", "origin", base], capture_output=True).returncode == 0
        )
    if not available:
        return {"baseSHA": None, "historyChanged": True, "commits": []}
    ancestry = run(
        ["git", "merge-base", "--is-ancestor", base, sha], capture_output=True
    )
    if ancestry.returncode not in (0, 1):
        raise ValueError("Could not check update ancestry")
    history = run(
        ["git", "log", "--format=%H%x00%s", f"{base}..{sha}"],
        capture_output=True,
        text=True,
        check=True,
    )
    commits = []
    for line in history.stdout.splitlines():
        commit_sha, subject = line.split("\0", 1)
        commits.append({"sha": commit_sha, "subject": subject})
    return {
        "baseSHA": base,
        "historyChanged": ancestry.returncode == 1,
        "commits": commits,
    }
