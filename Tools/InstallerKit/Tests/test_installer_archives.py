"""Exercise the automatic main archive matrix through its public command."""

from contextlib import redirect_stdout
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.InstallerKit import installer_distribution as distribution
from Tools.InstallerKit.installer_update_feed import GitHubUpdateFeed
from Tools.Tests.Fixtures.installer_update_fixtures import REPO


class ArchivePlanTests(unittest.TestCase):
    def test_main_push_requests_every_eligible_app_without_reading_previous_releases(
        self,
    ):
        head = "a" * 40
        event = {
            "repository": {"full_name": REPO},
            "before": "b" * 40,
            "after": head,
            "forced": False,
        }
        variables = {
            "WHERE_DISTRIBUTION_ENABLED": "true",
            "THROW_DISTRIBUTION_ENABLED": "true",
        }
        with (
            tempfile.TemporaryDirectory() as tmp,
            patch.dict(
                os.environ,
                GH_TOKEN="fixture",
                INSTALLER_VARIABLES=json.dumps(variables),
            ),
            patch.object(
                distribution,
                "github_fetch",
                side_effect=[
                    {"object": {"sha": head}},
                    {"truncated": False, "tree": [{"path": "Throw", "type": "tree"}]},
                ],
            ),
            patch.object(
                GitHubUpdateFeed,
                "load",
                side_effect=AssertionError("Unexpected release lookup"),
            ),
            redirect_stdout(io.StringIO()) as output,
        ):
            path = Path(tmp) / "event.json"
            path.write_text(json.dumps(event))
            status = distribution.main(
                [
                    "plan",
                    "--event",
                    str(path),
                    "--event-name",
                    "push",
                    "--repository",
                    REPO,
                    "--ref",
                    "refs/heads/main",
                    "--sha",
                    head,
                ]
            )
        self.assertEqual(status, 0)
        rows = dict(row.split("=", 1) for row in output.getvalue().splitlines())
        self.assertEqual(json.loads(rows.pop("apps")), ["where", "throw"])
        self.assertEqual(rows, {"action": "publish", "sha": head, "channel": "main"})
