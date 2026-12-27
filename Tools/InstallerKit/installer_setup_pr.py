"""Prepare an exact same-repository PR checkout and request its installable build."""

from contextlib import contextmanager
from dataclasses import dataclass
import json
from pathlib import Path
import re
import tempfile

from Tools.InstallerKit.distribution_policy import LABEL
from Tools.InstallerKit.workspace import require_launcher


@dataclass(frozen=True)
class PullRequest:
    repository: str
    number: int
    sha: str
    installable: bool


def read_pull_request(repository, number, command):
    if type(number) is not int or number < 1:
        raise ValueError("PR number must be a positive integer")
    value = json.loads(command(["gh", "api", f"repos/{repository}/pulls/{number}"]))

    def same_repository(branch):
        repo = branch.get("repo") if isinstance(branch, dict) else None
        return isinstance(repo, dict) and repo.get("full_name") == repository

    if (
        not isinstance(value, dict)
        or value.get("state") != "open"
        or not same_repository(value.get("head"))
        or not same_repository(value.get("base"))
    ):
        raise ValueError(
            "Setup requires an open PR from this repository; fork PRs cannot receive signing credentials."
        )
    if value.get("mergeable") is not True:
        raise ValueError(
            "PR mergeability is not confirmed. Resolve conflicts or wait for GitHub, then rerun setup."
        )
    sha = value.get("head", {}).get("sha")
    if not isinstance(sha, str) or not re.fullmatch(r"[0-9a-f]{40}", sha):
        raise ValueError("GitHub did not return an exact PR head")
    labels = value.get("labels")
    if not isinstance(labels, list) or not all(
        isinstance(label, dict) and isinstance(label.get("name"), str)
        for label in labels
    ):
        raise ValueError("GitHub did not return PR labels")
    return PullRequest(
        repository,
        number,
        sha,
        any(label.get("name") == LABEL for label in labels),
    )


def recheck_pull_request(pr, command):
    current = read_pull_request(pr.repository, pr.number, command)
    if current.sha != pr.sha or (pr.installable and not current.installable):
        raise ValueError(
            "The PR head or installable label changed during setup. Rerun setup for its current state."
        )
    return current


@contextmanager
def checkout(root, pr, command):
    # A private clone avoids changing the user's checkout or shared worktree registry.
    # Its object database borrows from root only for this context's lifetime.
    with tempfile.TemporaryDirectory(prefix=f"installer-pr-{pr.number}-") as temporary:
        source = Path(temporary) / "source"
        command(["git", "clone", "--shared", "--no-checkout", str(root), str(source)])
        command(
            [
                "git",
                "-C",
                str(source),
                "fetch",
                "--depth=1",
                f"https://github.com/{pr.repository}.git",
                pr.sha,
            ]
        )
        command(
            [
                "git",
                "-C",
                str(source),
                "-c",
                "core.hooksPath=/dev/null",
                "checkout",
                "--detach",
                pr.sha,
            ]
        )
        actual = command(["git", "-C", str(source), "rev-parse", "HEAD"]).strip()
        if actual != pr.sha:
            raise ValueError("PR checkout does not match the requested source")
        require_launcher(source)
        # Explicit --pr authorizes the selected source's tool configuration and build scripts.
        command(["mise", "trust", str(source / ".mise.toml")], cwd=source)
        command(["mise", "install"], cwd=source)
        yield source


def publication_request(pr, command):
    """Check eligibility once more before deciding which single GitHub write to send."""
    current = recheck_pull_request(pr, command)
    if current.installable:
        return [
            "gh",
            "workflow",
            "run",
            "installer-distribution.yml",
            "--repo",
            pr.repository,
            "--ref",
            "main",
            "-f",
            f"pull_request={pr.number}",
        ]
    # Adding the label triggers the controller. Never remove it to request a build.
    return [
        "gh",
        "pr",
        "edit",
        str(pr.number),
        "--repo",
        pr.repository,
        "--add-label",
        LABEL,
    ]
