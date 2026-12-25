"""Run the real distribution operations with unwanted dependencies unavailable."""

import shutil
import subprocess
import sys
import tempfile
import unittest

from Tools.repository import repository_root


ROOT = repository_root(__file__)


class DistributionBoundaryTests(unittest.TestCase):
    def test_policy_needs_only_observed_values(self):
        # -I excludes the checkout. Make only the standalone policy available.
        with tempfile.TemporaryDirectory() as tmp:
            shutil.copy(ROOT / "Tools/InstallerKit/distribution_policy.py", tmp)
            subprocess.run(
                [
                    sys.executable,
                    "-I",
                    "-B",
                    "-S",
                    "-c",
                    """
import os
import sys
from unittest.mock import patch

sys.path.insert(0, sys.argv[1])
def deny(*args, **kwargs):
    raise AssertionError("External access while deciding distribution")

with patch("builtins.open", deny), patch("io.open", deny), patch("time.sleep", deny), patch("socket.socket", deny), patch.object(os, "environ", object()):
    import distribution_policy as policy
    repo, sha = "fixture/Stuff", "a" * 40
    head = {"sha": sha, "repo": {"full_name": repo}}
    pr = {"head": head, "base": head, "labels": [{"name": "installable"}],
          "state": "open", "mergeable": None}
    event = {"repository": head["repo"], "number": 42, "action": "opened", "pull_request": pr}
    plan = policy.select_plan("pull_request_target", event, repo, "refs/heads/main", "b" * 40)
    assert plan == policy.Publication(sha, 42)
    assert policy.matches_source(plan, repo, pr)
    assert policy.decide(plan, repo, pr) is policy.Decision.WAIT
    pr["mergeable"] = True
    assert policy.decide(plan, repo, pr) is policy.Decision.APPROVE
    pr["labels"] = []
    assert policy.decide(plan, repo, pr) is policy.Decision.SKIP
    assert policy.decide(policy.Retirement(42), repo, pr) is policy.Decision.APPROVE
    assert policy.decide(policy.Publication(sha, None), repo, {"object": head}) is policy.Decision.APPROVE
""",
                    tmp,
                ],
                cwd=tmp,
                check=True,
            )
