"""Check release notes against a local repository with no network remotes."""

from functools import partial
import os
import subprocess
import tempfile
import unittest
from unittest.mock import Mock

from Tools.InstallerKit.Catalog.src.installer_catalog.catalog import BuildStatus
from Tools.InstallerKit.catalog_manager import apply_change, latest_release
from Tools.InstallerKit.git_history import changes_since
from Tools.InstallerKit.github_catalog import GitHubUpdateFeed
from Tools.InstallerKit.catalog_writer import publish_receipt
from Tools.InstallerKit.Tests.Support.catalog_fixtures import (
    APP,
    THROW,
    REPO,
    FEED_URL,
    FeedServer,
    empty,
    pull_request,
    receipt,
    release,
)


class ReleaseHistoryTests(unittest.TestCase):
    def setUp(self):
        root = tempfile.TemporaryDirectory()
        self.addCleanup(root.cleanup)
        self.root = root.name
        self.git("init", "-q")
        self.git("config", "user.email", "fixture@example.invalid")
        self.git("config", "user.name", "Fixture")
        self.git("config", "commit.gpgsign", "false")
        self.git("config", "core.hooksPath", "/dev/null")
        self.first = self.commit("First")
        self.second = self.commit("Second")
        self.third = self.commit("Third")

    def run_git(self, args, **kwargs):
        env = {
            "PATH": os.environ["PATH"],
            "GIT_ALLOW_PROTOCOL": "file",
            "GIT_CONFIG_NOSYSTEM": "1",
        }
        return subprocess.run(args, cwd=self.root, env=env, **kwargs)

    def git(self, *args):
        return self.run_git(
            ["git", *args], check=True, text=True, capture_output=True
        ).stdout.strip()

    def commit(self, subject):
        self.git("commit", "--allow-empty", "-qm", subject)
        return self.git("rev-parse", "HEAD")

    def test_first_release_and_unavailable_ancestry_are_distinct(self):
        self.assertEqual(
            changes_since(None, self.first, self.run_git),
            {"baseSHA": None, "historyChanged": False, "commits": []},
        )
        self.assertEqual(
            changes_since("f" * 40, self.third, self.run_git),
            {"baseSHA": None, "historyChanged": True, "commits": []},
        )

    def test_commit_history_keeps_skipped_commits_and_identifies_rewrites(self):
        changes = changes_since(self.first, self.third, self.run_git)
        self.assertEqual(
            changes,
            {
                "baseSHA": self.first,
                "historyChanged": False,
                "commits": [
                    {"sha": self.third, "subject": "Third"},
                    {"sha": self.second, "subject": "Second"},
                ],
            },
        )
        self.git("checkout", "--detach", self.first)
        rewritten = self.commit("Rewritten")
        self.assertEqual(
            changes_since(self.third, rewritten, self.run_git),
            {
                "baseSHA": self.third,
                "historyChanged": True,
                "commits": [{"sha": rewritten, "subject": "Rewritten"}],
            },
        )

    def test_release_notes_use_the_latest_accepted_build_of_this_app_and_channel(self):
        start = apply_change(empty(), APP, "pr-42", release(100, self.first))
        # Both newer sibling releases have a different source from either predecessor.
        start = apply_change(
            start, APP, "main", release(201, self.commit("Main"), channel="main")
        )
        start = apply_change(
            start, THROW, "pr-42", release(202, self.commit("Throw"), app_id="throw")
        )
        accepted = apply_change(start, APP, "pr-42", release(101, self.second))
        failed = apply_change(
            start,
            APP,
            "pr-42",
            BuildStatus("failed", {"run": 101, "attempt": 1}, self.second),
        )
        for prior, conflict, expected_bases in (
            (accepted, None, [self.second]),
            (failed, None, [self.first]),
            (start, 409, [self.first, self.second]),
            (start, 422, [self.first, self.second]),
        ):
            with self.subTest(conflict=conflict, bases=expected_bases):
                service = FeedServer(prior)
                if conflict:
                    service.rejected_write = (conflict, accepted)
                fetch = Mock(return_value=pull_request(sha=self.third))
                publish_receipt(
                    receipt(102, self.third),
                    GitHubUpdateFeed(REPO, "fake", service),
                    fetch,
                    FEED_URL,
                    history=partial(changes_since, run=self.run_git),
                )
                attempts = [
                    latest_release(catalog, "where", "pr-42")
                    for catalog in service.writes
                ]
                self.assertEqual(
                    [record["baseSHA"] for record in attempts], expected_bases
                )
                for record, base in zip(attempts, expected_bases):
                    expected = (
                        [self.third, self.second]
                        if base == self.first
                        else [self.third]
                    )
                    self.assertEqual([c["sha"] for c in record["commits"]], expected)
                self.assertEqual(fetch.call_count, len(expected_bases))
                self.assertEqual(service.dispatches, 1)
