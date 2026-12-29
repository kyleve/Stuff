"""Check the actual workflow handoff, then vary membership with small local sites."""

import base64
from contextlib import ExitStack, redirect_stderr
from dataclasses import replace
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

from Tools.Flyover import flyover_pages
from Tools.Flyover.flyover_bundle import Capture
from Tools.Flyover.flyover_render import render
from Tools.Flyover.Tests.Support.flyover_bundle_support import make_archive
from Tools.Flyover.Tests.Support.flyover_release_fixtures import (
    ReleaseStore,
    WHERE,
    REVIEW,
)
from Tools.Flyover.Tests.Support.flyover_test_support import write_viewer
from Tools.InstallerKit import github_catalog
from Tools.InstallerKit.catalog_snapshot import CatalogSnapshot
from Tools.InstallerKit.Examples.releases import (
    FEED_URL,
    REPO,
    catalog,
)
from Tools.InstallerKit.Tests.Support.release_catalogs import WHERE_DEV
from Tools.Pages import stage as pages
from Tools.repository import repository_root
from Tools.Testing.workflows import load_workflows
from Tools.Web.astro_site import resolve_mise


CHECKOUT = "c" * 40
EMPTY = {"schemaVersion": 3, "apps": []}


def catalog_response(published, revision):
    response = io.BytesIO(
        json.dumps(
            {
                "sha": revision,
                "content": base64.encodebytes(json.dumps(published).encode()).decode(),
                "encoding": "base64",
            }
        ).encode()
    )
    response.status = 200
    return response


class PagesStagingTests(unittest.TestCase):
    def setUp(self):
        self.contexts = ExitStack()
        self.addCleanup(self.contexts.close)
        self.root = Path(
            self.contexts.enter_context(
                tempfile.TemporaryDirectory(prefix="Pages attempt ")
            )
        )
        self.snapshot = self.root / "catalog.json"
        self.output = self.root / "site"
        self.captures = self.root / "flyover-input"
        self.result = self.root / "outputs"
        self.github = ReleaseStore()
        review = replace(REVIEW, title="Reviews & <QA>")
        self.contexts.enter_context(
            patch("Tools.Flyover.flyover_apps.load_apps", return_value=[WHERE, review])
        )

    def add(self, app_id, commit):
        capture = Capture(app_id, commit)
        archive = make_archive(self.root / app_id, capture)
        self.github.add(capture, archive.read_bytes())
        return capture

    def run_stage(self):
        with patch.dict(os.environ, GITHUB_OUTPUT=str(self.result)):
            return pages.main(
                [
                    "--snapshot",
                    str(self.snapshot),
                    "--repository",
                    REPO,
                    "--feed-url",
                    FEED_URL,
                    "--captures",
                    str(self.captures),
                    "--checkout-sha",
                    CHECKOUT,
                    "--output",
                    str(self.output),
                ]
            )

    def outputs(self):
        return dict(line.split("=", 1) for line in self.result.read_text().splitlines())

    def test_workflow_builds_and_rechecks_one_complete_site(self):
        (workflow,) = load_workflows(".github/workflows/installer-pages.yml")
        steps = workflow["jobs"]["build"]["steps"]
        runs = [shlex.split(step["run"]) for step in steps if "run" in step]
        variables = {
            "PAGES_WORK": str(self.root),
            "GITHUB_REPOSITORY": REPO,
            "INSTALLER_FEED_URL": FEED_URL,
            "CHECKOUT_SHA": CHECKOUT,
        }

        def arguments(module, operation):
            # Use the workflow's actual arguments without executing an upload.
            (args,) = [
                command[3:]
                for command in runs
                if command[:3] == ["python3", "-m", module.__name__]
                and operation in command
            ]
            return [Template(word).substitute(variables) for word in args]

        # Start like mise-action on a fresh runner. Trust saved by ./setup or
        # CircleCI would hide a missing setup step in the Pages workflow.
        checkout = repository_root(__file__)
        self.contexts.enter_context(
            patch.dict(
                os.environ,
                MISE_CONFIG_DIR=str(self.root / "mise-config"),
                MISE_STATE_DIR=str(self.root / "mise-state"),
                MISE_TRUSTED_CONFIG_PATHS=str(checkout),
            )
        )
        for command in runs:
            if command[:3] == ["python3", "-m", pages.__name__]:
                break
            if command[:2] == ["mise", "trust"]:
                subprocess.run([resolve_mise(), *command[1:]], cwd=checkout, check=True)

        published = catalog(WHERE_DEV)
        where = self.add("where", "a" * 40)
        with (
            patch.dict(os.environ, GH_TOKEN="fixture-token", GITHUB_REPOSITORY=REPO),
            patch("Tools.InstallerKit.github_api.build_opener") as opener,
            patch("Tools.Flyover.flyover_releases.GitHub", return_value=self.github),
        ):
            opener.return_value.open.return_value = catalog_response(
                published, "f" * 40
            )
            self.assertEqual(
                github_catalog.main(arguments(github_catalog, "--output")),
                0,
            )
            flyover_pages.main(arguments(flyover_pages, "fetch"))

        def replace_snapshot(source, directory, *, viewer):
            # Even an identical catalog at a newer revision must not change
            # which input the already rendered installer reports.
            self.snapshot.unlink()
            CatalogSnapshot(REPO, published, "d" * 40).write(self.snapshot)
            self.assertEqual(viewer, CHECKOUT)
            return render(source, directory, viewer=viewer)

        with (
            patch.dict(
                os.environ,
                GITHUB_OUTPUT=str(self.result),
                GITHUB_SHA="e" * 40,
                GH_TOKEN="fixture-token",
                GITHUB_TOKEN="fixture-token",
            ),
            patch.object(pages, "render", replace_snapshot),
            patch("subprocess.Popen", wraps=subprocess.Popen) as processes,
        ):
            self.assertEqual(pages.main(arguments(pages, "--snapshot")), 0)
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

        outputs = self.outputs()
        self.assertEqual(outputs["catalog-source"], "f" * 40)
        self.assertEqual(outputs["has-captures"], "true")
        self.assertEqual(
            json.loads(outputs["captures"]), {"where": where.tag, "mrreview": None}
        )
        self.assertEqual(
            json.loads((self.output / "updates.json").read_bytes()), published
        )
        self.assertTrue((self.output / "manifests/where/main/2-1.plist").is_file())
        self.assertTrue((self.output / "apps/where/index.html").is_file())
        editor = (self.output / "subway-tile/index.html").read_text()
        self.assertIn('href="/Stuff/subway-tile/tile.svg"', editor)
        self.assertTrue((self.output / "subway-tile/tile.svg").is_file())
        self.assertTrue((self.output / "flyover/where/index.html").is_file())
        self.assertFalse((self.output / "flyover/mrreview").exists())
        for name in ("catalog.json", "captures.json", "capture.zip", "capture.json"):
            self.assertFalse(list(self.output.rglob(name)))

        variables["CATALOG_SOURCE"] = outputs["catalog-source"]
        verify = arguments(github_catalog, "--verify-source")
        with (
            patch.dict(os.environ, GH_TOKEN="fixture-token"),
            patch("Tools.InstallerKit.github_api.build_opener") as opener,
        ):
            opener.return_value.open.side_effect = [
                catalog_response(published, "f" * 40),
                catalog_response(published, "d" * 40),
            ]
            self.assertEqual(github_catalog.main(verify), 0)
            with redirect_stderr(io.StringIO()) as error:
                self.assertEqual(github_catalog.main(verify), 1)
            self.assertIn("differs from the current catalog", error.getvalue())

    def stage(self):
        return pages.stage(
            snapshot=self.snapshot,
            repository=REPO,
            feed_url=FEED_URL,
            captures=self.captures,
            checkout_sha=CHECKOUT,
            output=self.output,
        )

    def simple_builders(self):
        self.contexts.enter_context(
            patch.object(
                pages,
                "build_installer",
                return_value={
                    "apps/index.html": b"library",
                    "updates.json": json.dumps(EMPTY).encode(),
                },
            )
        )
        self.contexts.enter_context(
            patch.object(pages, "build_editor", return_value={"index.html": b"editor"})
        )
        self.contexts.enter_context(
            patch("Tools.Flyover.flyover_render.build_shell", write_viewer)
        )
        CatalogSnapshot(REPO, EMPTY, None).write(self.snapshot)

    def test_two_viewers_can_use_different_commits_and_preserve_the_library(self):
        self.simple_builders()
        where = self.add("where", "a" * 40)
        review = self.add("mrreview", "b" * 40)
        flyover_pages.fetch(self.captures, self.github)
        self.assertEqual(
            self.stage(), ("first-use", {"where": where.tag, "mrreview": review.tag})
        )
        index = (self.output / "flyover/index.html").read_text()
        self.assertIn("Reviews &amp; &lt;QA&gt;", index)
        for capture in (where, review):
            self.assertIn(f"./{capture.app_id}/", index)
            manifest = self.output / "flyover" / capture.app_id / "manifest.json"
            self.assertEqual(
                json.loads(manifest.read_bytes())["build"]["commit"], capture.commit
            )
        self.assertEqual((self.output / "apps/index.html").read_bytes(), b"library")

    def test_removing_the_only_published_app_keeps_an_empty_directory(self):
        self.simple_builders()
        self.add("where", "a" * 40)
        with patch("Tools.Flyover.flyover_apps.load_apps", return_value=[REVIEW]):
            flyover_pages.fetch(self.captures, self.github)
            self.assertEqual(self.run_stage(), 0)
        outputs = self.outputs()
        self.assertEqual(outputs["has-captures"], "false")
        self.assertEqual(json.loads(outputs["captures"]), {"mrreview": None})
        self.assertEqual(outputs["catalog-source"], "first-use")
        index = self.output / "flyover/index.html"
        self.assertEqual(list(index.parent.iterdir()), [index])
        self.assertIn("No published atlases yet", index.read_text())
        self.assertIn("../apps/", index.read_text())
        self.assertNotIn("./where/", index.read_text())

    def test_mismatched_or_unverified_input_stops_before_building(self):
        published = {
            "repository": REPO,
            "catalog": catalog(WHERE_DEV),
            "revision": "c" * 40,
        }
        flyover_pages.fetch(self.captures, self.github)
        with patch.object(pages, "build_installer") as build:
            for record in (
                {**published, "repository": "other/repo"},
                {**published, "revision": None},
                {**published, "revision": "short"},
                {"repository": REPO, "catalog": catalog(WHERE_DEV), "firstUse": True},
            ):
                self.snapshot.write_text(json.dumps(record))
                with self.subTest(keys=record.keys()), self.assertRaises(ValueError):
                    self.stage()
            self.snapshot.write_text(json.dumps(published))
            for data in (
                '{"where": null}',
                '{"where":"old","where":null,"mrreview":null}',
            ):
                (self.captures / "captures.json").write_text(data)
                with self.subTest(selection=data), self.assertRaises(ValueError):
                    self.stage()
            build.assert_not_called()
        self.assertFalse(self.output.exists())

    def test_damaged_second_capture_leaves_no_partial_site_or_outputs(self):
        self.simple_builders()
        self.add("where", "a" * 40)
        self.add("mrreview", "b" * 40)
        flyover_pages.fetch(self.captures, self.github)
        (self.captures / "mrreview/capture.zip").write_bytes(b"damaged")
        with redirect_stderr(io.StringIO()) as error:
            self.assertEqual(self.run_stage(), 1)
        self.assertIn("archive", error.getvalue())
        self.assertFalse(self.result.exists())
        self.assertFalse(self.output.exists())

    def test_a_different_rendered_capture_cannot_supply_the_viewer(self):
        self.simple_builders()
        self.add("where", "a" * 40)
        flyover_pages.fetch(self.captures, self.github)

        def mismatched(*args, **kwargs):
            return {**render(*args, **kwargs), "digest": "sha256:" + "0" * 64}

        with (
            patch.object(pages, "render", mismatched),
            self.assertRaisesRegex(ValueError, "Wrong inputs"),
        ):
            self.stage()
        self.assertFalse(self.output.exists())
