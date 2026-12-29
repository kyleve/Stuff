from contextlib import redirect_stderr, redirect_stdout
from functools import cache
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from Tools.InstallerKit.Examples import installer_update_site_snapshots as snapshots
from Tools.InstallerKit.Examples.installer_update_fixtures import (
    example_branding,
    site_scenarios,
)
from Tools.InstallerKit.Examples.releases import REPO, FEED_URL
from Tools.InstallerKit.installer_site_data import prepared_sites
from Tools.InstallerKit.installer_update_site import render_site
from Tools.repository import repository_root


# The command and the state assertions share one independent render of all nine
# catalogs. The command still builds the actual fixtures in a fresh process.
reference_pages = cache(snapshots.pages)


class InstallerUpdateSiteSnapshotsTests(unittest.TestCase):
    def test_command_generates_current_production_html_and_replaces_old_fixtures(self):
        command = [
            sys.executable,
            "-m",
            "Tools.Tests.Fixtures.installer_update_site_snapshots",
        ]
        with tempfile.TemporaryDirectory(prefix="site snapshots ü ") as temporary:
            output = Path(temporary) / "bundle resources" / "pages.json"
            args = [*command, "--output", str(output)]
            environment = {
                "PATH": "/usr/bin:/bin",
                "PYTHONDONTWRITEBYTECODE": "1",
                "PYTHONPATH": str(repository_root(__file__)),
            }
            result = subprocess.run(
                args, cwd=temporary, env=environment, capture_output=True, text=True
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stderr, "")
            self.assertIn("Generated", result.stdout)
            expected = reference_pages()
            self.assertEqual(json.loads(output.read_text()), expected)
            output.write_text("outdated")
            with (
                patch.object(snapshots, "pages", return_value=expected),
                redirect_stdout(io.StringIO()),
            ):
                self.assertEqual(snapshots.main(["--output", str(output)]), 0)
            self.assertEqual(json.loads(output.read_text()), expected)
            help_result = subprocess.run(
                [*command, "--help"],
                cwd=temporary,
                env=environment,
                capture_output=True,
                text=True,
            )
            self.assertEqual(help_result.returncode, 0)
            self.assertIn("--output", help_result.stdout)

    def test_failed_replacement_preserves_previous_fixtures_and_removes_staging(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary) / "pages.json"
            output.write_text("previous fixtures")
            with (
                patch.object(
                    snapshots, "pages", return_value=[{"name": "Index", "html": "new"}]
                ),
                patch(
                    "Tools.InstallerKit.Examples.installer_update_fixtures.os.replace",
                    side_effect=OSError("disk full"),
                ),
                redirect_stderr(io.StringIO()) as stderr,
            ):
                self.assertEqual(snapshots.main(["--output", str(output)]), 1)
            self.assertIn("disk full", stderr.getvalue())
            self.assertEqual(output.read_text(), "previous fixtures")
            self.assertEqual(list(Path(temporary).iterdir()), [output])

    def test_state_matrix_contains_real_installs_retirement_and_empty_states(self):
        fixtures = {page["name"]: page["html"] for page in reference_pages()}
        self.assertEqual(
            set(fixtures),
            {
                "Index",
                "App",
                "Channel",
                "Retired",
                "Empty",
                "UnavailableHistory",
                "MissingDetails",
                "Preparing",
                "PreparingApp",
                "Failed",
                "Rebuilding",
                "Unpublished",
            },
        )
        self.assertIn("itms-services:", fixtures["Channel"])
        self.assertIn("Retain complete release notes", fixtures["Channel"])
        self.assertNotIn("itms-services:", fixtures["Retired"])
        self.assertNotIn("itms-services:", fixtures["Empty"])
        self.assertIn(
            "Complete commit history is unavailable", fixtures["UnavailableHistory"]
        )
        self.assertIn("Not recorded", fixtures["MissingDetails"])
        self.assertIn('class="app-icon placeholder"', fixtures["MissingDetails"])
        for name in ("Preparing", "Failed", "Unpublished"):
            self.assertNotIn("itms-services:", fixtures[name])
            self.assertNotIn("Channel retired", fixtures[name])
        self.assertIn("Preparing build", fixtures["Preparing"])
        self.assertIn("Preparing build", fixtures["PreparingApp"])
        self.assertIn("Build not published", fixtures["Failed"])
        self.assertIn("itms-services:", fixtures["Rebuilding"])
        self.assertIn("New build preparing", fixtures["Rebuilding"])

    def test_offline_index_inlines_the_built_css_and_both_example_icons(
        self,
    ):
        import base64

        with prepared_sites(
            [site_scenarios()["full"]], REPO, FEED_URL, branding=example_branding()
        ) as (site,):
            files = render_site(site.web)
        html = next(
            page["html"] for page in reference_pages() if page["name"] == "Index"
        )
        assets = {
            path: data for path, data in files.items() if path.startswith("assets/")
        }
        self.assertEqual(len(assets), 2)
        for path, data in assets.items():
            self.assertNotIn(FEED_URL[: -len("updates.json")] + path, html)
            self.assertIn(
                "data:image/png;base64," + base64.b64encode(data).decode(), html
            )
        self.assertNotIn('rel="stylesheet"', html)
        for path, data in files.items():
            if path.endswith(".css"):
                self.assertIn(data.decode(), html)

    def test_missing_built_assets_fail_instead_of_capturing_an_unstyled_page(self):
        files = {
            "index.html": b'<link rel="stylesheet" href="/Stuff/_astro/missing.css">'
        }
        with self.assertRaises(KeyError):
            snapshots.offline_html(files, "index.html")
