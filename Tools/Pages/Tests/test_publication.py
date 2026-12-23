"""Exercise the complete deployment with a fake catalog service."""

import base64
from contextlib import redirect_stderr, redirect_stdout
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

from Tools.InstallerKit.Website.Sources import installer_update_site
from Tools.InstallerKit.Distribution.Sources.installer_update_feed import (
    GitHubUpdateFeed,
)
from Tools.InstallerKit.Website.Fixtures.installer_update_fixtures import (
    FEED_URL,
    REPO,
    catalog,
    multiple_apps,
)
from Tools.Pages.Sources import build
from Tools.InstallerKit.Distribution.Sources import installer_update_feed
from Tools.repository import repository_root
from Tools.Web.Astro.Sources.astro_site import resolve_mise


def published(catalog):
    return {
        "sha": "revision",
        "encoding": "base64",
        "content": base64.b64encode(json.dumps(catalog).encode()).decode(),
    }


class PublicationTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="Pages deployment ü ")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.output = self.root / "site"

    def arguments(self, feed=FEED_URL, *, output=None):
        return [
            "--repository",
            REPO,
            "--feed-url",
            feed,
            "--output",
            str(output or self.output),
        ]

    def deploy(self, responses, *, expected_error=None):
        transport = Mock(side_effect=responses)

        def feed(repository, token):
            return GitHubUpdateFeed(repository, token, transport)

        with (
            patch.dict(os.environ, {"GH_TOKEN": "fixture-token"}),
            patch.object(installer_update_feed, "GitHubUpdateFeed", side_effect=feed),
            redirect_stdout(io.StringIO()) as stdout,
            redirect_stderr(io.StringIO()) as stderr,
        ):
            status = build.main(["--published-catalog", *self.arguments()])
        if expected_error:
            self.assertEqual(status, 1)
            self.assertEqual(stdout.getvalue(), "")
            self.assertIn(expected_error, stderr.getvalue())
            self.assertFalse(self.output.exists())
        else:
            self.assertEqual(status, 0, stderr.getvalue())
            self.assertEqual(stderr.getvalue(), "")
            self.assertIn("Prepared", stdout.getvalue())
        self.assertEqual(transport.call_count, len(responses))
        for call in transport.call_args_list:
            self.assertEqual(call.args[0].method, "GET")

    def test_offline_pages_and_website_need_no_distributor(self):
        result = subprocess.run(
            [
                sys.executable,
                "-B",
                "-c",
                """
import sys
sys.modules["Tools.InstallerKit.Distribution"] = None
sys.modules["Tools.InstallerKit.Signing"] = None
from Tools.Pages.Sources import build
from Tools.InstallerKit.Website.Sources.installer_site_data import prepare_site
from Tools.InstallerKit.Website.Fixtures.installer_update_fixtures import catalog, REPO, FEED_URL

print(prepare_site(catalog(), REPO, FEED_URL).data["apps"][0]["id"])
""",
            ],
            text=True,
            capture_output=True,
            cwd=repository_root(__file__),
            env={"PATH": os.environ["PATH"]},
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(result.stdout.strip(), "where")

    def test_published_catalog_command_builds_an_empty_site_before_first_publication(
        self,
    ):
        self.deploy([None, None])
        self.assertEqual(
            json.loads((self.output / "updates.json").read_text()),
            {"schemaVersion": 3, "apps": []},
        )
        self.assertIn(
            "No builds are available yet", (self.output / "apps/index.html").read_text()
        )
        self.assertFalse((self.output / "manifests").exists())
        self.assertFalse((self.output / "index.html").exists())
        editor = self.output / "subway-tile"
        html = (editor / "index.html").read_text()
        self.assertIn('href="/Stuff/subway-tile/tile.svg"', html)
        self.assertIn('src="/Stuff/subway-tile/_astro/', html)
        self.assert_editor_preview(html, "https://fixture.github.io/Stuff/subway-tile/")
        self.assertTrue(
            (editor / "station-type.jpg").read_bytes().startswith(b"\xff\xd8\xff")
        )
        self.assertTrue((editor / "tile.svg").is_file())
        self.assertTrue(list((editor / "_astro").glob("paint.worker-*.js")))

    def test_published_catalog_command_keeps_existing_builds_and_retired_history(self):
        value = multiple_apps()
        value["apps"][0]["channels"][1]["active"] = False
        value["apps"][1]["channels"].append(
            {
                "name": "pr-43",
                "active": False,
                "releases": [],
                "buildStatus": {
                    "state": "preparing",
                    "id": {"run": 3, "attempt": 1},
                    "sha": "3" * 40,
                },
            }
        )
        self.deploy([published(value)])
        self.assertEqual(json.loads((self.output / "updates.json").read_text()), value)
        self.assertFalse((self.output / "manifests/where/pr-42").exists())
        self.assertFalse((self.output / "manifests/example/pr-43").exists())
        for path in (
            "manifests/where/main/2-1.plist",
            "manifests/example/pr-42/2-1.plist",
            "subway-tile/index.html",
        ):
            self.assertTrue((self.output / path).is_file())

    def test_published_catalog_read_failure_stops_before_build_or_output(self):
        for responses, message in (
            ([ValueError("api.github.com: HTTP 403")], "HTTP 403"),
            ([OSError("connection lost")], "connection lost"),
            ([published({"schemaVersion": 2})], "Unsupported update catalog"),
            ([None, {"ref": "installer-update-feed"}], "updates.json is missing"),
            ([None, OSError("branch lookup failed")], "branch lookup failed"),
        ):
            with (
                self.subTest(message=message),
                patch.object(build, "render_site") as render,
            ):
                self.deploy(responses, expected_error=message)
                render.assert_not_called()

    def test_editor_uses_the_feed_directory_on_a_custom_domain(self):
        source = self.root / "updates.json"
        source.write_text(json.dumps({"schemaVersion": 3, "apps": []}))
        with redirect_stdout(io.StringIO()), redirect_stderr(io.StringIO()) as stderr:
            status = build.main(
                [
                    "--catalog",
                    str(source),
                    *self.arguments("https://installs.example/updates.json"),
                ]
            )
        self.assertEqual(status, 0, stderr.getvalue())
        html = (self.output / "subway-tile/index.html").read_text()
        self.assertIn('href="/subway-tile/tile.svg"', html)
        self.assertIn('src="/subway-tile/_astro/', html)
        self.assert_editor_preview(html, "https://installs.example/subway-tile/")

    def assert_editor_preview(self, html, url):
        # Link unfurlers read the published head before the editor runs.
        head = html.split("</head>", 1)[0]
        self.assertIn(f'rel="canonical" href="{url}"', head)
        self.assertIn(f'property="og:url" content="{url}"', head)
        self.assertIn('property="og:title" content="Station Type', head)
        self.assertRegex(head, r'property="og:description" content="[^"]+"')
        self.assertIn(f'property="og:image" content="{url}station-type.jpg"', head)
        self.assertIn('name="twitter:card" content="summary_large_image"', head)
        self.assertIn(f'name="twitter:image" content="{url}station-type.jpg"', head)

    def test_incomplete_editor_stops_publication_before_exposing_the_installer(self):
        def incomplete(root, name, base_url, output):
            output.mkdir()
            if name != "stuff-subway-mosaic":
                (output / "index.html").write_text(name)

        with patch.object(build, "build_workspace", side_effect=incomplete):
            self.deploy(
                [published(catalog())], expected_error="did not produce index.html"
            )

    def test_old_workflow_cannot_upload_the_installer_alone(self):
        with (
            patch.dict(os.environ, {"GH_TOKEN": "fixture-token"}),
            patch.object(GitHubUpdateFeed, "load_for_deployment") as read,
            redirect_stderr(io.StringIO()) as errors,
            self.assertRaises(SystemExit) as stopped,
        ):
            installer_update_site.main(["--published-catalog", *self.arguments()])
        self.assertEqual(stopped.exception.code, 2)
        self.assertIn("Tools.Pages.Sources.build", errors.getvalue())
        read.assert_not_called()
        self.assertFalse(self.output.exists())

    def test_offline_installer_build_is_independent_of_a_broken_editor(self):
        value = catalog()
        source = self.root / "updates.json"
        source.write_text(json.dumps(value))
        arguments = ["--catalog", str(source), *self.arguments()]
        with (
            patch.object(
                build, "build_workspace", side_effect=ValueError("broken editor")
            ) as editor,
            patch.object(GitHubUpdateFeed, "load_for_deployment") as read,
            redirect_stderr(io.StringIO()) as errors,
        ):
            self.assertEqual(build.main(arguments), 1)
            self.assertIn("broken editor", errors.getvalue())
            self.assertFalse(self.output.exists())
            with redirect_stdout(io.StringIO()):
                self.assertEqual(
                    installer_update_site.main(arguments), 0, errors.getvalue()
                )
            read.assert_not_called()
            editor.assert_called_once()

        # The subprocess cannot see the injected failures. Compare its files
        # with the installer command we just ran while those faults were active.
        workspace = self.root / "workspace"
        result = subprocess.run(
            [
                resolve_mise(),
                "exec",
                "node",
                "--",
                "npm",
                "run",
                "build",
                "--workspace",
                "stuff-installer-site",
                "--",
                "--catalog",
                str(source),
                *self.arguments(output=workspace),
            ],
            cwd=repository_root(__file__),
            env={**os.environ, "GH_TOKEN": "", "npm_config_offline": "true"},
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, 0, result.stderr)

        def files(root):
            return {
                path.relative_to(root).as_posix(): path.read_bytes()
                for path in root.rglob("*")
                if path.is_file()
            }

        self.assertEqual(files(workspace), files(self.output))
        self.assertTrue((workspace / "apps/index.html").is_file())
        self.assertFalse((workspace / "subway-tile").exists())
        self.assertFalse((workspace / "flyover").exists())
