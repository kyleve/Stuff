"""Exercise the trusted distribution plan with actual push and release history."""

from contextlib import redirect_stderr, redirect_stdout
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.InstallerKit import installer_distribution as distribution
from Tools.InstallerKit.installer_update_feed import GitHubUpdateFeed
from Tools.Tests.ci_test_support import GitRepository
from Tools.Tests.Fixtures.installer_update_fixtures import catalog, FEED_URL, REPO


class SubwayArchiveTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name) / "source"
        self.root.mkdir()
        self.repo = GitRepository(self.root)
        self.repo.write("Web/SubwayMosaic/src/sign.ts", "first edit")
        self.before = self.repo.commit()
        self.repo.write("Web/SubwayMosaic/src/sign.ts", "second edit")
        self.repo.write("Plans/street-signs/review.md", "Illustrations")
        self.head = self.repo.commit()
        self.checkout = self.root
        self.catalog = catalog()
        self.channel = self.catalog["apps"][0]["channels"][0]
        self.release = self.channel["releases"][0]
        self.release["sha"] = self.repo.base

    def plan(
        self, *, kind="push", before=None, forced=False, sha=None, feed_error=None
    ):
        event = self.root.parent / "push.json"
        event.write_text(
            json.dumps(
                {
                    "repository": {"full_name": REPO},
                    "before": before or self.before,
                    "after": self.head,
                    "forced": forced,
                }
            )
        )
        output = io.StringIO()
        self.errors = io.StringIO()
        with (
            patch.dict(os.environ, GH_TOKEN="fixture", INSTALLER_FEED_URL=FEED_URL),
            patch.object(distribution, "repository_root", return_value=self.checkout),
            patch.object(
                distribution,
                "github_fetch",
                return_value={"object": {"sha": self.head}},
            ),
            patch.object(
                GitHubUpdateFeed,
                "load",
                side_effect=feed_error,
                return_value=(self.catalog, "version"),
            ),
            redirect_stdout(output),
            redirect_stderr(self.errors),
        ):
            self.assertEqual(
                distribution.main(
                    [
                        "plan",
                        "--app",
                        "where",
                        "--event",
                        str(event),
                        "--event-name",
                        kind,
                        "--repository",
                        REPO,
                        "--ref",
                        "refs/heads/main",
                        "--sha",
                        sha or self.head,
                    ]
                ),
                0,
                self.errors.getvalue(),
            )
        return output.getvalue()

    def assert_publishes(self, **overrides):
        self.assertEqual(
            self.plan(**overrides), f"action=publish\nsha={self.head}\nchannel=main\n"
        )

    def test_web_push_skips_across_consecutive_merges_in_shallow_controller(self):
        self.repo.git("config", "uploadpack.allowFilter", "true")
        with tempfile.TemporaryDirectory() as clone:
            self.checkout = Path(clone)
            self.repo.git("clone", "--depth=1", self.root.as_uri(), clone)
            missing = (self.root.parent / "unavailable").as_uri()
            self.repo.git("-C", clone, "remote", "set-url", "origin", missing)
            self.assert_publishes()
            self.repo.git(
                "-C", clone, "remote", "set-url", "origin", self.root.as_uri()
            )
            self.assertEqual(self.plan(), "action=skip\nsha=\nchannel=\n")
            self.assertIn("Subway Mosaic", self.errors.getvalue())
        self.checkout = self.root
        self.release["sha"] = self.before
        self.assertEqual(self.plan(), "action=skip\nsha=\nchannel=\n")

    def test_superseded_app_change_still_needs_a_build(self):
        self.repo.write("Where/Where/App.swift", "new app code")
        self.before = self.repo.commit()
        self.repo.write("Web/SubwayMosaic/src/sign.ts", "third edit")
        self.head = self.repo.commit()
        self.assert_publishes()
        self.release["sha"] = self.before
        self.assertEqual(self.plan(), "action=skip\nsha=\nchannel=\n")
        self.assert_publishes(before=self.repo.base)

    def test_web_test_documentation_alone_still_publishes(self):
        self.before = self.head
        self.repo.write("Web/SubwayMosaic/tests/Guide.md", "Run the browser tests")
        self.head = self.repo.commit()
        self.assert_publishes()

    def test_editor_change_with_site_guides_still_skips_the_archive(self):
        self.repo.write("Tools/InstallerKit/Site/Guide.md", "Installer site guide")
        self.repo.write("Shared/Flyover/Web/tests/Guide.md", "Flyover test guide")
        guides = self.repo.commit()
        self.repo.write("Web/SubwayMosaic/src/sign.ts", "third edit")
        self.head = self.repo.commit()
        self.assertEqual(self.plan(), "action=skip\nsha=\nchannel=\n")
        self.assertEqual(self.plan(before=guides), "action=skip\nsha=\nchannel=\n")
        self.repo.write("Tools/InstallerKit/Site/src/help.md", "Rendered content")
        self.head = self.repo.commit()
        self.assert_publishes()

    def test_new_policy_or_unsafe_guide_cannot_earn_an_archive_skip(self):
        path = "Web/SubwayMosaic/tests/Guide.md"
        self.repo.write(path, "Test guide")
        (self.root / path).chmod(0o755)
        self.head = self.repo.commit()
        self.assert_publishes()
        (self.root / path).chmod(0o644)
        self.repo.write("Web/SubwayMosaic/src/.ciconfig", "invalid")
        self.head = self.repo.commit()
        self.assert_publishes()

    def test_manual_forced_mixed_and_unverified_pushes_still_publish(self):
        self.assert_publishes(kind="workflow_dispatch")
        self.assert_publishes(forced=True)
        self.assert_publishes(forced=None)
        self.assert_publishes(sha="a" * 40)
        self.assert_publishes(before="b" * 40)
        self.assert_publishes(before=self.head)
        self.repo.write("package-lock.json", "shared dependency")
        self.head = self.repo.commit()
        self.assert_publishes()

    def test_feed_lookup_failure_retains_archive_without_logging_response(self):
        self.assert_publishes(feed_error=ValueError("private response"))
        self.assertNotIn("private response", self.errors.getvalue())
        self.assertIn("Keeping the archive", self.errors.getvalue())

    def test_missing_failed_or_unverifiable_release_still_publishes(self):
        for changes in (
            {"active": False},
            {"releases": []},
            {"buildStatus": {"state": "preparing"}},
            {"buildStatus": {"state": "failed"}},
        ):
            with self.subTest(changes=changes), patch.dict(self.channel, changes):
                self.assert_publishes()
        for changes in (
            {"sha": "c" * 40},
            {"sha": self.repo.base.upper()},
            {"publishedAt": "bad timestamp"},
            {"manifestURL": "wrong feed"},
        ):
            with self.subTest(changes=changes), patch.dict(self.release, changes):
                self.assert_publishes()
        with patch.dict(self.channel, releases=[self.release, self.release]):
            self.assert_publishes()
        with patch.dict(self.catalog, apps=[]):
            self.assert_publishes()
