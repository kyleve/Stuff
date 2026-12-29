from contextlib import redirect_stderr, redirect_stdout
import hashlib
import io
import json
from pathlib import Path
import plistlib
import signal
import subprocess
import sys
import tempfile
from types import MappingProxyType
import unittest
from unittest.mock import patch

from Tools.InstallerKit.catalog_project import tool_paths
from Tools.InstallerKit.installer_installation import asset_url, manifest_url
from Tools.InstallerKit.Tests.Support.registrations import (
    ENROLLMENT,
    settings,
    write_json,
)
from Tools.InstallerKit.installer_site_data import (
    SiteBranding,
    prepared_sites,
    registered_branding,
)
from Tools.InstallerKit.installer_update_site import (
    BUILD_ROOT,
    ASTRO_ROOT,
    main,
    render_site,
    build_installer,
    stage_input,
)
from Tools.repository import repository_root
from Tools.Web.astro_site import build_astro
from Tools.Web.site_files import read_tree
from Tools.InstallerKit.Tests.Support.release_catalogs import (
    WHERE_DEV,
    where_and_example,
)
from Tools.InstallerKit.Examples.releases import (
    catalog,
    identity,
    FEED_URL,
    REPO,
)


def where_only_branding():
    # Keep history for a removed app alongside a registered one, even if the
    # checkout later enrolls a real product named "example".
    return patch(
        "Tools.InstallerKit.installer_update_site.registered_branding",
        return_value=SiteBranding([WHERE_DEV], Path(__file__).parent),
    )


def run_site(output, source):
    return main(
        [
            "build",
            "--catalog",
            str(source),
            "--repository",
            REPO,
            "--feed-url",
            FEED_URL,
            "--output",
            str(output),
        ]
    )


class InstallerUpdateSiteTests(unittest.TestCase):
    def test_invalid_destination_stops_before_catalog_read_or_tool_setup(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / "file").touch()
            for parent in (root / "missing", root / "file"):
                with (
                    self.subTest(parent=parent),
                    redirect_stderr(io.StringIO()) as stderr,
                ):
                    self.assertEqual(run_site(parent / "site", root / "not-read"), 1)
                    self.assertIn("output parent", stderr.getvalue())

    def test_retired_pages_invocations_cannot_produce_an_installer_only_artifact(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            output = root / "site"
            for source in (
                ["--published-catalog"],
                ["--catalog", str(root / "old.json")],
            ):
                with (
                    self.subTest(source=source),
                    redirect_stderr(io.StringIO()) as error,
                    self.assertRaises(SystemExit),
                ):
                    main(
                        [
                            *source,
                            "--repository",
                            REPO,
                            "--feed-url",
                            FEED_URL,
                            "--output",
                            str(output),
                        ]
                    )
                self.assertIn("fresh App Install Site run on main", error.getvalue())
                self.assertFalse(output.exists())

    def test_interrupted_lookup_does_not_start_an_install(self):
        interrupted = subprocess.CompletedProcess(
            ["mise", "which", "python"], -signal.SIGTERM
        )
        with (
            patch(
                "Tools.InstallerKit.catalog_project.resolve_mise", return_value="mise"
            ),
            patch(
                "Tools.InstallerKit.catalog_project.subprocess.run",
                return_value=interrupted,
            ) as run,
            self.assertRaises(subprocess.CalledProcessError),
        ):
            tool_paths()
        run.assert_called_once()
        self.assertEqual(run.call_args.args[0][:2], ["mise", "which"])

    def test_retired_history_stays_visible_without_install_actions(self):
        value = where_and_example()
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
        with where_only_branding():
            files = build_installer(value, REPO, FEED_URL)
        self.assertEqual(json.loads(files["updates.json"]), value)
        retired = files["apps/where/pr-42/index.html"]
        self.assertIn(b"Channel retired", retired)
        self.assertNotIn(b"itms-services", retired)
        self.assertIn(b"itms-services", files["apps/example/pr-42/index.html"])
        self.assertFalse(
            any(
                name.startswith(("manifests/where/pr-42/", "manifests/example/pr-43/"))
                for name in files
            )
        )

    def test_untrusted_ipa_url_stops_the_site_command_before_output(self):
        value = catalog(WHERE_DEV)
        value["apps"][0]["channels"][0]["releases"][0]["ipaURL"] = (
            "https://evil.example/Where.ipa"
        )
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "updates.json"
            path.write_text(json.dumps(value))
            output = Path(temporary) / "site"
            with (
                where_only_branding(),
                redirect_stderr(io.StringIO()) as stderr,
                redirect_stdout(io.StringIO()) as stdout,
            ):
                self.assertEqual(run_site(output, path), 1)
            self.assertIn("IPA URL", stderr.getvalue())
            self.assertTrue(stderr.getvalue().startswith("error:"))
            self.assertEqual(stdout.getvalue(), "")
            self.assertFalse(output.exists())

    def test_public_command_handles_paths_with_spaces_and_help_outside_the_repository(
        self,
    ):
        command = [
            sys.executable,
            "-S",
            "-m",
            "Tools.InstallerKit.installer_update_site",
        ]
        environment = {
            "PATH": "/usr/bin:/bin",
            "PYTHONDONTWRITEBYTECODE": "1",
            "PYTHONPATH": str(repository_root(__file__)),
        }
        with tempfile.TemporaryDirectory(prefix="site fixture ü ") as temporary:
            root = Path(temporary)
            help_result = subprocess.run(
                [*command, "build", "--help"],
                cwd=root,
                env=environment,
                capture_output=True,
                text=True,
            )
            self.assertEqual(help_result.returncode, 0, help_result.stderr)
            self.assertIn("--catalog", help_result.stdout)
            source = root / "updates.json"
            source.write_text(json.dumps(catalog(WHERE_DEV)))
            result = subprocess.run(
                [
                    *command,
                    "build",
                    "--catalog",
                    str(source),
                    "--repository",
                    REPO,
                    "--feed-url",
                    FEED_URL,
                    "--output",
                    str(root / "site"),
                ],
                cwd=root,
                env=environment,
                capture_output=True,
                text=True,
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stderr, "")
            self.assertIn("Prepared", result.stdout)
            self.assertTrue((root / "site/apps/where/main/index.html").is_file())
            self.assertFalse((root / "site/subway-tile").exists())
            self.assertEqual(len(list((root / "site/assets/where").glob("*.png"))), 2)

    def test_missing_artwork_and_older_build_details_have_explicit_fallbacks(self):
        value = catalog(
            identity("example", 'Example <Dev> & "App"', "com.example.development")
        )
        for channel in value["apps"][0]["channels"]:
            for release in channel["releases"]:
                del release["buildDetails"]
        with where_only_branding():
            files = build_installer(value, REPO, FEED_URL)
        self.assertFalse(any(path.startswith("assets/") for path in files))
        detail = files["apps/example/main/index.html"].decode()
        self.assertIn('class="app-icon placeholder"', detail)
        self.assertIn("Not recorded", detail)
        self.assertIn("Example &lt;Dev&gt; &amp; &quot;App&quot;", detail)
        self.assertNotIn("0.9.2", detail)
        self.assertIn("itms-services:", detail)

    def test_an_app_needs_only_public_registration_fields_to_render(self):
        value = catalog(identity("sample", "Sample Dev", "com.example.sample"))
        fields = {
            "id": "sample",
            "name": "Sample Dev",
            "bundleIdentifier": "com.example.sample",
            "site": {"subtitle": "A public description"},
        }
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            write_json(root / ENROLLMENT, ["Sample"])
            app = root / settings("Sample") / "app.json"
            write_json(app, fields)
            with prepared_sites(
                [value],
                REPO,
                FEED_URL,
                branding=registered_branding(root),
            ) as (site,):
                self.assertIsNone(site.install)
                self.assertEqual(
                    {path.name for path in site.web.iterdir()}, {"site.json", "public"}
                )
                self.assertEqual(read_tree(site.web / "public"), {})
                files = render_site(site.web)
                self.assertIn(b"A public description", files["apps/sample/index.html"])
                self.assertFalse(any(name.startswith("manifests/") for name in files))
                self.assertNotIn("updates.json", files)
            write_json(
                app,
                {
                    **fields,
                    "signedBundles": ["private"],
                    "site": {**fields["site"], "future": "private"},
                },
            )
            self.assertEqual(registered_branding(root).registrations, [fields])

    def test_missing_registered_artwork_fails_command_before_any_site_is_written(self):
        broken = {
            **WHERE_DEV,
            "site": {"subtitle": "An app", "icon": "missing-icon.png"},
        }
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            source = root / "updates.json"
            source.write_text(json.dumps(catalog(WHERE_DEV)))
            with (
                patch(
                    "Tools.InstallerKit.installer_update_site.registered_branding",
                    return_value=SiteBranding([broken], root),
                ),
                redirect_stdout(io.StringIO()) as stdout,
                redirect_stderr(io.StringIO()) as stderr,
            ):
                self.assertEqual(
                    run_site(root / "site", source),
                    1,
                )
            self.assertEqual(stdout.getvalue(), "")
            self.assertIn("missing-icon.png", stderr.getvalue())
            self.assertFalse((root / "site").exists())

    def test_homepage_only_installs_main_and_app_pages_keep_prs_separate(self):
        value = where_and_example()
        with where_only_branding():
            files = build_installer(value, REPO, FEED_URL)
        home = files["apps/index.html"].decode()
        self.assertIn("Where Dev", home)
        self.assertIn("Example Dev", home)
        self.assertNotIn("pr-42", home)
        self.assertIn("apps/where/", home)
        self.assertIn("apps/example/", home)
        for app in value["apps"]:
            app_id = app["id"]
            page = files[f"apps/{app_id}/index.html"].decode()
            self.assertIn(f"apps/{app_id}/pr-42/", page)
            other = "example" if app_id == "where" else "where"
            self.assertNotIn(f"apps/{other}/pr-42/", page)
            item = plistlib.loads(files[f"manifests/{app_id}/pr-42/2-1.plist"])[
                "items"
            ][0]
            self.assertEqual(
                item["metadata"]["bundle-identifier"], app["bundleIdentifier"]
            )
            self.assertEqual(item["metadata"]["title"], app["name"])
            self.assertIn(f"installer-{app_id}-pr-42-2-1", item["assets"][0]["url"])

    def test_app_without_main_has_navigation_but_no_pr_install_on_homepage(self):
        value = catalog(WHERE_DEV)
        value["apps"][0]["channels"] = value["apps"][0]["channels"][1:]
        with where_only_branding():
            files = build_installer(value, REPO, FEED_URL)
        self.assertIn(b"Where Dev", files["apps/index.html"])
        self.assertIn(b"No main build", files["apps/index.html"])
        self.assertNotIn(b"itms-services", files["apps/index.html"])
        self.assertIn(b"itms-services", files["apps/where/index.html"])

    def test_astro_build_failure_reports_diagnostics_and_exposes_no_partial_output(
        self,
    ):
        with tempfile.TemporaryDirectory() as temporary:
            source = Path(temporary) / "updates.json"
            source.write_text(json.dumps(catalog(WHERE_DEV)))
            output = Path(temporary) / "site"
            failure = subprocess.CompletedProcess(
                [], 23, stdout="build log", stderr="template failed"
            )
            with (
                where_only_branding(),
                patch(
                    "Tools.Web.astro_site.run",
                    return_value=failure,
                ),
                redirect_stdout(io.StringIO()) as stdout,
                redirect_stderr(io.StringIO()) as stderr,
            ):
                status = run_site(output, source)
            self.assertEqual(status, 1)
            self.assertEqual(stdout.getvalue(), "")
            self.assertIn("exit 23", stderr.getvalue())
            self.assertIn("template failed", stderr.getvalue())
            self.assertEqual(list(Path(temporary).iterdir()), [source])

    def test_simultaneous_builds_keep_their_catalogs_and_generated_files_isolated(self):
        from concurrent.futures import ThreadPoolExecutor

        inputs = (
            catalog(identity("first", "First App", "com.example.first")),
            catalog(identity("second", "Second App", "com.example.second")),
        )
        with where_only_branding(), ThreadPoolExecutor(max_workers=2) as executor:
            results = list(
                executor.map(
                    lambda value: build_installer(value, REPO, FEED_URL), inputs
                )
            )
        for value, files in zip(inputs, results):
            self.assertEqual(json.loads(files["updates.json"]), value)
            app = value["apps"][0]
            self.assertIn(f"apps/{app['id']}/main/index.html", files)
            self.assertIn(app["name"].encode(), files["apps/index.html"])
        self.assertNotIn("apps/second/index.html", results[0])
        self.assertNotIn("apps/first/index.html", results[1])

    def test_dependency_optimizer_cache_is_written_inside_the_build_workspace(self):
        BUILD_ROOT.mkdir(exist_ok=True)
        with (
            prepared_sites([catalog(WHERE_DEV)], REPO, FEED_URL, branding=None) as (
                site,
            ),
            tempfile.TemporaryDirectory(prefix="cache-", dir=BUILD_ROOT) as temporary,
        ):
            workspace = Path(temporary)
            environment = stage_input(site.web, workspace)
            build_astro(ASTRO_ROOT, workspace, environment)
            metadata = list(
                Path(environment["INSTALLER_SITE_CACHE"]).rglob("_metadata.json")
            )
            self.assertTrue(
                metadata,
                "Vite must write its optimizer cache inside this build's isolated cache directory",
            )

    def test_custom_domain_and_nested_base_keep_navigation_and_assets_on_the_current_host(
        self,
    ):
        for base in (
            "https://installs.example/",
            "https://installs.example/nested/catalog/",
        ):
            value = catalog(WHERE_DEV)
            feed = base + "updates.json"
            for channel in value["apps"][0]["channels"]:
                for release in channel["releases"]:
                    release["manifestURL"] = manifest_url(
                        feed, "where", channel["name"], release["id"]
                    )
            with self.subTest(base=base):
                from urllib.parse import urlsplit

                root = urlsplit(base).path
                files = build_installer(value, REPO, feed)
                self.assertNotIn("index.html", files)
                home = files["apps/index.html"].decode()
                self.assertIn(f'href="{root}apps/"', home)
                detail = files["apps/where/main/index.html"].decode()
                self.assertIn(f'href="{root}apps/">All apps</a>', detail)
                self.assertIn(f'href="{root}apps/where/"', home)
                self.assertIn(f'src="{root}assets/where/', home)
                self.assertIn("https%3A%2F%2Finstalls.example%2F", home)
                self.assertEqual(json.loads(files["updates.json"]), value)


class PublishedInstallerSiteTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.files = MappingProxyType(
            build_installer(catalog(WHERE_DEV), REPO, FEED_URL)
        )

    def test_site_feed_and_manifests_share_exact_releases_and_escape_commit_subjects(
        self,
    ):
        files = self.files
        self.assertEqual(json.loads(files["updates.json"]), catalog(WHERE_DEV))
        self.assertIn(b"Install Where Dev", files["apps/index.html"])
        detail = files["apps/where/pr-42/index.html"].decode()
        self.assertNotIn("<script>", detail)
        self.assertIn("&lt;script&gt;", detail)
        self.assertIn("itms-services://?action=download-manifest", detail)
        self.assertIn("manifests%2Fwhere%2Fpr-42%2F2-1.plist", detail)
        self.assertIn(
            f'<dt>Pull request</dt><dd><a href="https://github.com/{REPO}/pull/42">#42</a></dd>',
            detail,
        )
        self.assertNotIn(b"<dt>Pull request</dt>", files["apps/where/main/index.html"])
        for run in (1, 2):
            item = plistlib.loads(files[f"manifests/where/pr-42/{run}-1.plist"])[
                "items"
            ][0]
            self.assertEqual(
                item["assets"][0]["url"],
                asset_url(REPO, "where", "pr-42", {"run": run, "attempt": 1}),
            )

    def test_trusted_artwork_is_packaged_once_with_content_addresses_and_dark_appearance(
        self,
    ):
        files = self.files
        directory = repository_root(__file__) / settings("Where")
        site = json.loads((directory / "app.json").read_bytes())["site"]
        assets = [path for path in files if path.startswith("assets/")]
        self.assertEqual(len(assets), 2)
        for path in (site["icon"], site["darkIcon"]):
            contents = (directory.parent / path).read_bytes()
            relative = f"assets/where/{hashlib.sha256(contents).hexdigest()[:16]}.png"
            self.assertEqual(files[relative], contents)
            for page in (
                "apps/index.html",
                "apps/where/index.html",
                "apps/where/main/index.html",
            ):
                self.assertIn(relative.encode(), files[page])
        self.assertIn(b'media="(prefers-color-scheme: dark)"', files["apps/index.html"])

    def test_build_information_uses_published_metadata_and_links_to_the_exact_run(self):
        detail = self.files["apps/where/pr-42/index.html"].decode()
        for content in (
            "48.3 MB",
            "0.9.2",
            "27.0+",
            "Oct 18, 2026",
            "00:00 UTC",
            "com.stuff.where.development",
            "actions/runs/2/attempts/1",
            "pull/42",
        ):
            self.assertIn(content, detail)

    def test_astro_preserves_exact_publication_files_and_does_not_ship_client_scripts(
        self,
    ):
        with prepared_sites(
            [catalog(WHERE_DEV)],
            REPO,
            FEED_URL,
            branding=registered_branding(),
            install=True,
        ) as (site,):
            assets = read_tree(site.web / "public")
            self.assertTrue(all(name.startswith("assets/") for name in assets))
            expected = {**assets, **read_tree(site.install)}
        for path, content in expected.items():
            self.assertEqual(self.files[path], content, path)
        self.assertFalse(any(path.endswith((".js", ".mjs")) for path in self.files))
