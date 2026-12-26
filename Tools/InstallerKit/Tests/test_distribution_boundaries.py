"""Run the real distribution operations with unwanted dependencies unavailable."""

import base64
import hashlib
import json
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
import unittest

from Tools.InstallerKit.Catalog.src.installer_catalog.catalog import (
    validate_and_encode_feed,
)
from Tools.InstallerKit.Catalog.src.installer_catalog.installation import (
    installation_files,
)
from Tools.InstallerKit.installer_apps import load_app
from Tools.InstallerKit.Tests.Support.catalog_fixtures import (
    FEED_URL,
    REPO,
    pull_request,
    where_catalog,
)
from Tools.InstallerKit.Tests.Support.isolated_command import invoke
from Tools.repository import repository_root
from Tools.InstallerKit.Tests.Support.where_distribution_fixtures import (
    SHA,
    WIDGET_PROFILE,
    publication_stamps,
    write_ipa,
)


ROOT = repository_root(__file__)


class DistributionBoundaryTests(unittest.TestCase):
    def run_without(self, unavailable, *cases):
        # Import the existing caller fixtures only after blocking their dependencies.
        result = subprocess.run(
            [
                sys.executable,
                "-B",
                "-S",
                "-c",
                """
import sys
import unittest

for module in sys.argv.pop(1).split(","):
    sys.modules["Tools.InstallerKit." + module] = None
unittest.main(module=None)
""",
                ",".join(unavailable),
                *(f"Tools.InstallerKit.Tests.{case}" for case in cases),
            ],
            cwd=ROOT,
            capture_output=True,
            text=True,
        )
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_pages_reads_the_published_catalog_without_either_command(self):
        self.run_without(
            ("installer_distribution", "installer_update_feed"),
            "test_installer_update_site.InstallerUpdateSiteTests."
            "test_published_catalog_command_keeps_existing_builds_and_retired_history",
        )

    def test_reader_needs_no_signing_or_release_clients(self):
        self.run_without(
            (
                "archive_request",
                "circleci_archive",
                "circleci_distribution",
                "signing_profiles",
                "github_api",
                "github_releases",
            ),
            "test_ipa",
        )

    def test_archive_and_download_need_no_publication_tools(self):
        publication = (
            "installer_distribution",
            "publication",
            "github_releases",
            "installer_update_feed",
            "catalog_writer",
            "github_catalog",
            "git_history",
        )
        self.run_without(publication, "test_circleci_archive")
        self.run_without(
            (*publication, "circleci_archive", "signing_profiles"),
            "test_circleci_distribution",
        )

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
    manual = {"repository": head["repo"], "inputs": {"pull_request": "42"}}
    request = policy.select_request("workflow_dispatch", manual, repo, "refs/heads/main", "b" * 40)
    assert request == policy.ManualPullRequest(42)
    assert request.plan(repo, pr) == policy.Publication(sha, 42)
    plan = policy.select_request("pull_request_target", event, repo, "refs/heads/main", "b" * 40)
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


class CommandHandoffTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.event = self.root / "event.json"
        self.receipt = self.root / "receipt.json"
        self.pr = pull_request()
        self.event.write_text(
            json.dumps(
                {
                    "action": "synchronize",
                    "number": 42,
                    "repository": {"full_name": REPO},
                    "pull_request": self.pr,
                }
            )
        )
        self.event_args = [
            "--event",
            self.event,
            "--event-name",
            "pull_request_target",
            "--ref",
            "refs/heads/main",
            "--sha",
            "b" * 40,
            "--repository",
            REPO,
        ]
        self.site_args = ["--repository", REPO, "--feed-url", FEED_URL]

    def test_skipped_plan_and_absent_receipt_need_neither_the_other_command_nor_github(
        self,
    ):
        self.event.write_text(
            json.dumps({"action": "edited", "repository": {"full_name": REPO}})
        )
        output, plan = invoke("installer_distribution", "plan", *self.event_args)
        self.assertEqual(output, "action=skip\nsha=\nchannel=\napps=[]\n")
        output, feed = invoke(
            "installer_update_feed", "--receipt", self.receipt, *self.site_args
        )
        self.assertIn("unchanged", output)
        for result in (plan, feed):
            self.assertEqual(
                result, {"reads": [], "uploads": [], "writes": [], "dispatches": 0}
            )

    def test_progress_and_superseded_cleanup_need_no_distribution_or_release_service(
        self,
    ):
        args = [
            "--app",
            "where",
            "--channel",
            "main",
            "--sha",
            SHA,
            "--run",
            "2",
            "--attempt",
            "1",
            *self.site_args,
        ]
        _, preparing = invoke(
            "installer_update_feed", "--status", "preparing", *args, head=SHA
        )
        [catalog] = preparing["writes"]
        channel = catalog["apps"][0]["channels"][0]
        self.assertEqual(channel["buildStatus"]["state"], "preparing")
        self.assertFalse(channel["active"])

        _, cleanup = invoke(
            "installer_update_feed",
            "--clear-superseded",
            *args,
            catalog=catalog,
            head="b" * 40,
        )
        [cleared] = cleanup["writes"]
        self.assertNotIn("buildStatus", cleared["apps"][0]["channels"][0])
        for result in (preparing, cleanup):
            self.assertEqual(result["reads"], ["catalog", "main"])
            self.assertEqual(result["dispatches"], 1)

    def finish(self, ipa, **options):
        return invoke(
            "installer_distribution",
            "finish",
            "--app",
            "where",
            *self.event_args,
            "--ipa",
            ipa,
            "--run",
            "12",
            "--attempt",
            "1",
            "--receipt",
            self.receipt,
            "--feed-url",
            FEED_URL,
            head="b" * 40,
            pr=self.pr,
            **options,
        )

    def test_a_newer_catalog_supersedes_a_missing_profile_but_never_a_wrong_run(self):
        ipa = self.root / "app.ipa"
        catalog = where_catalog(13)
        write_ipa(ipa, publication_stamps(run="99"))
        _, wrong = self.finish(ipa, catalog=catalog, error="IPA InstallerRun")
        self.assertEqual(
            wrong, {"reads": [], "uploads": [], "writes": [], "dispatches": 0}
        )
        self.assertFalse(self.receipt.exists())

        write_ipa(ipa, publication_stamps(), omit=WIDGET_PROFILE)
        output, older = self.finish(ipa, catalog=catalog)
        self.assertIn("newer published build", output)
        self.assertEqual(
            older, {"reads": ["catalog"], "uploads": [], "writes": [], "dispatches": 0}
        )
        self.assertFalse(self.receipt.exists())

    def test_lost_approval_or_a_moved_head_prevents_release_and_receipt(self):
        ipa = self.root / "app.ipa"
        write_ipa(ipa, publication_stamps())
        for pr in (dict(self.pr, labels=[]), pull_request(sha="d" * 40)):
            with self.subTest(pr=pr):
                self.pr = pr
                output, effects = self.finish(ipa)
                self.assertIn("Skipped:", output)
                self.assertEqual(
                    effects,
                    {
                        "reads": ["catalog", "pr"],
                        "uploads": [],
                        "writes": [],
                        "dispatches": 0,
                    },
                )
                self.assertFalse(self.receipt.exists())

    def test_a_same_size_replacement_during_the_pr_check_cannot_change_the_upload(self):
        ipa = self.root / "app.ipa"
        other = self.root / "replacement.ipa"
        write_ipa(ipa, publication_stamps())
        write_ipa(other, {**publication_stamps(), "InstallerGitSHA": "d" * 40})
        expected, replacement = ipa.read_bytes(), other.read_bytes()
        self.assertEqual(len(expected), len(replacement))
        self.assertNotEqual(expected, replacement)
        _, effects = self.finish(ipa, replace_ipa=(other, ipa))
        self.assertEqual(ipa.read_bytes(), replacement)
        [uploaded] = effects["uploads"]
        self.assertEqual(base64.b64decode(uploaded), expected)
        digest = hashlib.sha256(expected).hexdigest()
        self.assertEqual(effects["assets"][0]["digest"], "sha256:" + digest)
        self.assertIn(digest, effects["release"]["body"])
        self.assertIn("/commit/" + SHA, effects["release"]["body"])
        receipt = json.loads(self.receipt.read_text())
        self.assertEqual(receipt["sha"], SHA)
        self.assertEqual(receipt["buildDetails"]["sizeBytes"], len(expected))

    def test_finish_hands_the_exact_receipt_to_a_writer_without_upload_access(self):
        ipa = self.root / "app.ipa"
        write_ipa(ipa, publication_stamps())
        expected = ipa.read_bytes()
        _, finish = self.finish(ipa)
        self.assertEqual(finish["reads"], ["catalog", "pr", "main"])
        self.assertEqual(finish["writes"], [])
        self.assertEqual(finish["dispatches"], 0)
        self.assertEqual(finish["release"]["target_commitish"], "b" * 40)
        self.assertEqual(finish["release"]["tag_name"], "installer-where-pr-42-12-1")
        self.assertIs(finish["release"]["draft"], False)
        [uploaded] = finish["uploads"]
        self.assertEqual(base64.b64decode(uploaded), expected)
        [asset] = finish["assets"]
        self.assertEqual(
            asset["digest"], "sha256:" + hashlib.sha256(expected).hexdigest()
        )

        content = self.receipt.read_bytes()
        build = json.loads(content)
        self.assertEqual(
            (build["run"], build["attempt"], build["sha"]), ("12", "1", SHA)
        )
        self.assertEqual(
            build["ipaURL"],
            "https://github.com/fixture/Stuff/releases/download/installer-where-pr-42-12-1/app.ipa",
        )
        self.assertEqual(build["ipaURL"], asset["browser_download_url"])
        self.assertEqual(build["buildDetails"]["sizeBytes"], len(expected))
        self.assertFalse({"pullRequestTitle", "baseSHA", "commits"} & build.keys())

        args = ["--receipt", self.receipt, *self.site_args]
        _, stale = invoke("installer_update_feed", *args, pr=dict(self.pr, labels=[]))
        self.assertEqual(
            stale,
            {"reads": ["catalog", "pr"], "uploads": [], "writes": [], "dispatches": 0},
        )
        _, fresh = invoke(
            "installer_update_feed", *args, pr=pull_request("Current title")
        )
        self.assertEqual(self.receipt.read_bytes(), content)
        self.assertEqual(fresh["reads"], ["catalog", "pr"])
        self.assertEqual(fresh["dispatches"], 1)
        [catalog] = fresh["writes"]
        feed = validate_and_encode_feed(
            catalog, REPO, FEED_URL, {"where": load_app("where")}
        )
        files = dict(installation_files(catalog, feed))
        manifest = "manifests/where/pr-42/12-1.plist"
        self.assertEqual(set(files), {"updates.json", manifest})
        [release] = json.loads(files["updates.json"])["apps"][0]["channels"][0][
            "releases"
        ]
        self.assertEqual(release["pullRequestTitle"], "Current title")
        self.assertEqual(release["id"], {"run": 12, "attempt": 1})
        for field in ("sha", "ipaURL", "manifestURL", "bundleVersion", "buildDetails"):
            self.assertEqual(release[field], build[field])
        self.assertEqual(
            release["manifestURL"], f"https://fixture.github.io/Stuff/{manifest}"
        )
        [item] = plistlib.loads(files[manifest])["items"]
        self.assertEqual(
            item["assets"], [{"kind": "software-package", "url": build["ipaURL"]}]
        )
        self.assertEqual(item["metadata"]["bundle-version"], build["bundleVersion"])

        del build["run"]
        self.receipt.write_text(json.dumps(build))
        _, invalid = invoke("installer_update_feed", *args, pr=self.pr, error="'run'")
        self.assertEqual(
            invalid, {"reads": [], "uploads": [], "writes": [], "dispatches": 0}
        )
