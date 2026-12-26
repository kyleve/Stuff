"""Run the real distribution operations with unwanted dependencies unavailable."""

import base64
from copy import deepcopy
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


# App version, workflow run and archive attempt are independent identities.
BUNDLE_VERSION = "427"
CREATE = "POST /releases"
UPLOAD = "POST /releases/123/assets?name=app.ipa"
PUBLISH = "PATCH /releases/123"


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

    def assert_only_reads(self, effects, *expected):
        self.assertEqual(
            effects,
            {
                "reads": list(expected),
                "release_writes": [],
                "writes": [],
                "dispatches": 0,
            },
        )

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
            self.assert_only_reads(result)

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

    def finish(self, ipa, *, pr=None, receipt=None, **options):
        return invoke(
            "installer_distribution",
            "finish",
            "--app",
            "where",
            *self.event_args,
            "--source-sha",
            SHA,
            "--output",
            ipa.with_name("summary.md"),
            "--ipa",
            ipa,
            "--run",
            "12",
            "--attempt",
            "1",
            "--receipt",
            self.receipt if receipt is None else receipt,
            "--feed-url",
            FEED_URL,
            head="b" * 40,
            pr=self.pr if pr is None else pr,
            **options,
        )

    def test_a_newer_catalog_supersedes_a_missing_profile_but_never_a_wrong_run(self):
        ipa = self.root / "app.ipa"
        catalog = where_catalog(13)
        write_ipa(ipa, publication_stamps(run="99"))
        _, wrong = self.finish(ipa, catalog=catalog, error="IPA InstallerRun")
        self.assert_only_reads(wrong)
        self.assertFalse(self.receipt.exists())

        write_ipa(ipa, publication_stamps(), omit=WIDGET_PROFILE)
        output, older = self.finish(ipa, catalog=catalog)
        self.assertIn("newer published build", output)
        self.assert_only_reads(older, "catalog")
        self.assertFalse(ipa.with_name("summary.md").exists())
        self.assertFalse(self.receipt.exists())

    def test_lost_approval_or_a_moved_head_prevents_release_and_receipt(self):
        ipa = self.root / "app.ipa"
        write_ipa(ipa, publication_stamps())
        for pr in (dict(self.pr, labels=[]), pull_request(sha="d" * 40)):
            with self.subTest(pr=pr):
                output, effects = self.finish(ipa, pr=pr)
                self.assertIn("Skipped:", output)
                self.assert_only_reads(effects, "catalog", "pr")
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
        stored = effects["stored"]
        self.assertEqual(base64.b64decode(stored["ipa"]), expected)
        digest = hashlib.sha256(expected).hexdigest()
        self.assertEqual(stored["assets"][0]["digest"], "sha256:" + digest)
        self.assertIn(digest, stored["release"]["body"])
        self.assertIn("/commit/" + SHA, stored["release"]["body"])
        receipt = json.loads(self.receipt.read_text())
        self.assertEqual(receipt["sha"], SHA)
        self.assertEqual(receipt["buildDetails"]["sizeBytes"], len(expected))

    def test_finish_hands_the_exact_receipt_to_a_writer_without_upload_access(self):
        ipa = self.root / "app.ipa"
        write_ipa(ipa, {**publication_stamps(), "CFBundleVersion": BUNDLE_VERSION})
        expected = ipa.read_bytes()
        _, finish = self.finish(ipa)
        summary = ipa.with_name("summary.md").read_text()
        self.assertIn("https://fixture.github.io/Stuff/apps/where/pr-42/", summary)
        self.assertIn(SHA, summary)
        self.assertEqual(finish["reads"], ["catalog", "pr", "main"])
        self.assertEqual(finish["writes"], [])
        self.assertEqual(finish["dispatches"], 0)
        self.assertEqual(finish["release_writes"], [CREATE, UPLOAD, PUBLISH])
        stored = finish["stored"]
        self.assertEqual(stored["release"]["target_commitish"], "b" * 40)
        self.assertEqual(stored["release"]["tag_name"], "installer-where-pr-42-12-1")
        self.assertIs(stored["release"]["draft"], False)
        self.assertEqual(base64.b64decode(stored["ipa"]), expected)
        [asset] = stored["assets"]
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

        self.check_writer(self.receipt)

        args = ["--receipt", self.receipt, *self.site_args]
        del build["run"]
        self.receipt.write_text(json.dumps(build))
        _, invalid = invoke("installer_update_feed", *args, pr=self.pr, error="'run'")
        self.assert_only_reads(invalid)

    def check_writer(self, receipt):
        content = receipt.read_bytes()
        build = json.loads(content)
        self.assertEqual(build["bundleVersion"], BUNDLE_VERSION)
        args = ["--receipt", receipt, *self.site_args]
        _, stale = invoke("installer_update_feed", *args, pr=dict(self.pr, labels=[]))
        self.assert_only_reads(stale, "catalog", "pr")
        _, fresh = invoke(
            "installer_update_feed", *args, pr=pull_request("Current title")
        )
        self.assertEqual(receipt.read_bytes(), content)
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
        self.assertEqual(item["metadata"]["bundle-version"], BUNDLE_VERSION)

    def new_job(self, original, **options):
        # Each job gets a new directory and interpreter, even on the same runner.
        directory = Path(tempfile.mkdtemp(dir=self.root))
        ipa = directory / "app.ipa"
        ipa.write_bytes(original)
        receipt = directory / "receipt.json"
        _, effects = self.finish(ipa, receipt=receipt, **options)
        self.assertEqual(effects["writes"], [])
        self.assertEqual(effects["dispatches"], 0)
        return effects, receipt

    def test_recovery_repeats_only_unfinished_writes_and_hands_off_the_same_receipt(
        self,
    ):
        ipa = self.root / "original.ipa"
        write_ipa(ipa, {**publication_stamps(), "CFBundleVersion": BUNDLE_VERSION})
        original = ipa.read_bytes()
        clean, clean_receipt = self.new_job(original)
        write_ipa(ipa, {**publication_stamps(), "CFBundleVersion": "428"})
        replacement = ipa.read_bytes()
        self.assertEqual(len(replacement), len(original))
        for lost, saved, remaining in (
            (CREATE, [CREATE], [UPLOAD, PUBLISH]),
            (UPLOAD, [CREATE, UPLOAD], [PUBLISH]),
            (PUBLISH, [CREATE, UPLOAD, PUBLISH], []),
        ):
            with self.subTest(lost=lost):
                failed, missing = self.new_job(
                    original,
                    releases={"lose_reply": lost},
                    error="<urlopen error lost release reply>",
                )
                self.assertFalse(missing.exists())
                self.assertEqual(failed["release_writes"], saved)
                remote = failed["stored"]
                self.assertIs(remote["release"]["draft"], lost != PUBLISH)
                self.assertEqual(len(remote["assets"]), 0 if lost == CREATE else 1)

                denied, missing = self.new_job(
                    original,
                    releases={"stored": remote},
                    workflow_attempt=2,
                    pr=dict(self.pr, labels=[]),
                )
                self.assertFalse(missing.exists())
                self.assert_only_reads(denied, "catalog", "pr")

                refused, missing = self.new_job(
                    replacement,
                    releases={"stored": remote},
                    workflow_attempt=2,
                    error="Existing release does not match this build",
                )
                self.assertFalse(missing.exists())
                self.assertEqual(refused["release_writes"], [])
                self.assertEqual(refused["stored"], remote)

                recovered, receipt = self.new_job(
                    original, releases={"stored": remote}, workflow_attempt=2
                )
                self.assertEqual(recovered["reads"], ["catalog", "pr"])
                self.assertEqual(recovered["release_writes"], remaining)
                self.assertEqual(recovered["stored"], clean["stored"])
                self.assertEqual(receipt.read_bytes(), clean_receipt.read_bytes())
                self.check_writer(receipt)

    def test_equal_catalog_build_can_recover_but_damaged_assets_never_get_a_receipt(
        self,
    ):
        ipa = self.root / "original.ipa"
        write_ipa(ipa, publication_stamps())
        original = ipa.read_bytes()
        clean, first = self.new_job(original)
        retry, recovered = self.new_job(
            original,
            catalog=where_catalog(12),
            releases={"stored": clean["stored"]},
            workflow_attempt=2,
        )
        self.assertEqual(retry["release_writes"], [])
        self.assertEqual(recovered.read_bytes(), first.read_bytes())

        for draft in (True, False):
            for change in (
                {"digest": "sha256:wrong"},
                {"size": len(original) + 1},
                {"state": "starter"},
                {"browser_download_url": "https://other.example/app.ipa"},
            ):
                with self.subTest(draft=draft, change=change):
                    damaged = deepcopy(clean["stored"])
                    damaged["release"]["draft"] = draft
                    damaged["assets"][0].update(change)
                    refused, absent = self.new_job(
                        original,
                        releases={"stored": damaged},
                        workflow_attempt=2,
                        error="Release IPA verification failed",
                    )
                    self.assertFalse(absent.exists())
                    self.assertEqual(refused["release_writes"], [])
                    self.assertEqual(refused["stored"], damaged)

    def test_changed_asset_id_at_publication_never_yields_a_receipt(self):
        ipa = self.root / "app.ipa"
        write_ipa(ipa, publication_stamps())
        _, effects = self.finish(
            ipa,
            releases={"published_asset_changes": {"id": 789}},
            error="Published release IPA identity changed",
        )
        self.assertEqual(effects["release_writes"], [CREATE, UPLOAD, PUBLISH])
        self.assertFalse(self.receipt.exists())
