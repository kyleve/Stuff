"""The public tree must contain both sites and none of the private inputs."""

import base64
import io
import json
import os
from pathlib import Path
import shlex
from string import Template
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from Tools.InstallerKit import github_catalog
from Tools.InstallerKit.Examples.installer_update_fixtures import (
    FEED_URL,
    REPO,
    catalog,
)
from Tools.Pages import stage as pages
from Tools.Testing.workflows import load_workflows


class PagesStagingTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        self.snapshot = root / "catalog.json"
        self.output = root / "site"

    def test_workflow_builds_both_sites_from_the_fetched_catalog(self):
        (workflow,) = load_workflows(".github/workflows/installer-pages.yml")
        steps = workflow["jobs"]["build"]["steps"]
        variables = {
            "PAGES_WORK": str(self.snapshot.parent),
            "GITHUB_REPOSITORY": REPO,
            "INSTALLER_FEED_URL": FEED_URL,
        }

        # Use the workflow's arguments so a renamed flag or mismatched input
        # path fails here, without running a deployment or invoking a shell.
        def arguments(module):
            prefix = f"python3 -m {module.__name__} "
            (command,) = [
                step["run"] for step in steps if step.get("run", "").startswith(prefix)
            ]
            return [
                Template(word).substitute(variables)
                for word in shlex.split(command)[3:]
            ]

        published = catalog()
        response = io.BytesIO(
            json.dumps(
                {
                    "sha": "f" * 40,
                    "content": base64.encodebytes(
                        json.dumps(published).encode()
                    ).decode(),
                    "encoding": "base64",
                }
            ).encode()
        )
        response.status = 200
        with (
            patch.dict(os.environ, GH_TOKEN="fixture-token"),
            patch("Tools.InstallerKit.github_api.build_opener") as opener,
        ):
            opener.return_value.open.return_value = response
            self.assertEqual(github_catalog.main(arguments(github_catalog)), 0)

        with (
            patch.dict(
                os.environ, GH_TOKEN="fixture-token", GITHUB_TOKEN="fixture-token"
            ),
            patch("subprocess.Popen", wraps=subprocess.Popen) as processes,
        ):
            self.assertEqual(pages.main(arguments(pages)), 0)
        commands = [call.args[0] for call in processes.call_args_list]
        (sync,) = [command for command in commands if command[1] == "sync"]
        self.assertLessEqual(
            {"--locked", "--offline", "--no-cache", "--no-editable"}, set(sync)
        )
        self.assertTrue(
            any(
                command[1:4] == ["-I", "-m", "installer_catalog"]
                for command in commands
            )
        )
        for call in processes.call_args_list:
            env = call.kwargs["env"]
            self.assertNotIn("fixture-token", str(call))
            self.assertEqual(env["MISE_OFFLINE"], "1")
            self.assertEqual(env["MISE_NO_HOOKS"], "1")
            self.assertEqual(env["MISE_AUTO_INSTALL"], "0")
        self.assertEqual(
            json.loads((self.output / "updates.json").read_bytes()), published
        )
        self.assertTrue((self.output / "manifests/where/main/2-1.plist").is_file())
        self.assertTrue((self.output / "apps/where/index.html").is_file())
        self.assertFalse((self.output / "catalog.json").exists())
        editor = (self.output / "subway-tile/index.html").read_text()
        self.assertIn('href="/Stuff/subway-tile/tile.svg"', editor)
        self.assertTrue((self.output / "subway-tile/tile.svg").is_file())

    def test_mismatched_or_unverified_input_stops_before_building(self):
        published = {"repository": REPO, "catalog": catalog(), "revision": "c" * 40}
        for record in (
            {**published, "repository": "other/repo"},
            {**published, "revision": None},
            {**published, "revision": "short"},
            {"repository": REPO, "catalog": catalog(), "firstUse": True},
        ):
            self.snapshot.write_text(json.dumps(record))
            with (
                self.subTest(keys=record.keys()),
                patch("Tools.Pages.stage.build_installer") as build,
                self.assertRaises(ValueError),
            ):
                pages.stage(self.snapshot, REPO, FEED_URL, self.output)
            build.assert_not_called()
            self.assertFalse(self.output.exists())

    def test_a_partial_or_overlapping_result_never_exposes_the_site(self):
        self.snapshot.write_text(
            json.dumps({"repository": REPO, "catalog": catalog(), "revision": "a" * 40})
        )
        installer = {"apps/index.html": b"apps"}
        editor = {"index.html": b"editor"}
        for apps, station in (
            ({}, editor),
            (installer, {}),
            ({**installer, "subway-tile/index.html": b"old"}, editor),
        ):
            with (
                self.subTest(apps=apps, station=station),
                patch("Tools.Pages.stage.build_installer", return_value=apps),
                patch("Tools.Pages.stage.build_editor", return_value=station),
                self.assertRaises(ValueError),
            ):
                pages.stage(self.snapshot, REPO, FEED_URL, self.output)
            self.assertFalse(self.output.exists())
