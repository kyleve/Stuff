"""Exercise the trusted archive matrix through the distribution command."""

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
    def plan(self, current, *, tree=()):
        head = "a" * 40
        event = {
            "repository": {"full_name": REPO},
            "before": "b" * 40,
            "after": head,
            "forced": False,
            "commits": [{"modified": ["README.md"]}],
        }
        variables = {
            "WHERE_DISTRIBUTION_ENABLED": "true",
            "THROW_DISTRIBUTION_ENABLED": "true",
        }
        responses = [
            {"object": {"sha": current}},
            {"truncated": False, "tree": list(tree)},
        ]
        with (
            tempfile.TemporaryDirectory() as tmp,
            patch.dict(os.environ, INSTALLER_VARIABLES=json.dumps(variables)),
            patch.object(distribution, "github_fetch", side_effect=responses) as fetch,
            patch.object(GitHubUpdateFeed, "load") as load,
            redirect_stdout(io.StringIO()) as output,
        ):
            path = Path(tmp) / "event.json"
            path.write_text(json.dumps(event))
            result = distribution.main(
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
        self.assertEqual(result, 0)
        load.assert_not_called()
        return output.getvalue(), [call.args[0] for call in fetch.call_args_list]

    def test_even_a_readme_push_builds_every_enabled_app_present_at_the_head(self):
        head = "a" * 40
        output, requests = self.plan(head, tree=[{"path": "Throw", "type": "tree"}])
        self.assertEqual(
            output,
            f'action=publish\nsha={head}\nchannel=main\napps=["where","throw"]\n',
        )
        self.assertEqual(
            requests,
            [f"repos/{REPO}/git/ref/heads/main", f"repos/{REPO}/git/trees/{head}"],
        )
        output, _ = self.plan(head)
        self.assertEqual(
            output, f'action=publish\nsha={head}\nchannel=main\napps=["where"]\n'
        )

    def test_superseded_push_stops_before_inspecting_source(self):
        output, requests = self.plan("c" * 40)
        self.assertEqual(output, "action=skip\nsha=\nchannel=\napps=[]\n")
        self.assertEqual(requests, [f"repos/{REPO}/git/ref/heads/main"])
