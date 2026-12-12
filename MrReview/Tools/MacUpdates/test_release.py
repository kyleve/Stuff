"""Rehearse releases without Apple credentials, a live login job or a network."""

from contextlib import ExitStack, redirect_stdout
import fcntl
import hashlib
import io
import json
import os
import shutil
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import unittest
import urllib.request
from unittest.mock import patch

import publish
import release
import release_service as service
from sparkle_tools import tuist_directory

sys.path.insert(0, str(tuist_directory().parent))
from Tools.InstallerKit.installer_installation import manifest, manifest_url
from Tools.InstallerKit.github_releases import asset_url

API = "mr-review-0013"
URL = "https://mini.example.ts.net/mr-review-updates/"
SHA = "a" * 40
MAC = ["--mac", "--team", "ABCD123456", "--url", URL, "--build", "5", "--notes", "Test"]
BOTH = MAC + ["--phone", "--service"]


class Rehearsal(unittest.TestCase):
    def setUp(self):
        stack = ExitStack()
        self.addCleanup(stack.close)
        self.log = stack.enter_context(redirect_stdout(io.StringIO()))
        base = Path(stack.enter_context(tempfile.TemporaryDirectory())).resolve()
        self.root = base / "next"
        self.old = base / "installed"
        self.checkout = base / "library"
        self.checkout.mkdir()
        for root in [self.old, self.root]:
            binary = root / service.BINARY
            binary.parent.mkdir(parents=True)
            binary.write_bytes(b"test executable")
        self.public = base / "updates/public"
        self.public.mkdir(parents=True)
        self.feed = self.public / "appcast.xml"
        self.feed.write_bytes(self.feed_for(4))
        self.previous = self.feed.read_bytes()
        self.job = {
            "Label": service.LABEL,
            "WorkingDirectory": str(self.old),
            "ProgramArguments": [
                str(self.old / service.BINARY),
                str(self.checkout),
                "serve",
            ],
            "EnvironmentVariables": {"MR_REVIEW_HOME": str(base / "private")},
        }
        self.plist = base / "job.plist"
        self.plist.write_bytes(plistlib.dumps(self.job))
        self.home = service.storage(self.job)
        self.stamp = self.home / "registration/build"
        self.stamp.parent.mkdir(parents=True)
        self.stamp.write_text(API)
        self.stamp.with_name("identity.pem").write_bytes(b"first identity")
        self.lock = stack.enter_context((self.home / "owner.lock").open("wb"))
        self.running = True
        fcntl.flock(self.lock, fcntl.LOCK_EX)
        self.events = []
        self.fail_start = False
        self.plans = [{"series": "Plan", "worktree": "test-worktree"}]
        self.plan_pages = []
        self.fail_remote_feed = False
        self.missing_signature = False
        identity = {"run": 100, "attempt": 2}
        self.phone = dict(
            id=identity,
            sha=SHA,
            bundleVersion="1",
            manifestURL=manifest_url(
                release.FEED, "mrreview", release.CHANNEL, identity
            ),
            ipaURL=asset_url("kyleve/Stuff", "mrreview", release.CHANNEL, identity),
        )
        self.channel = dict(name=release.CHANNEL, active=True, releases=[self.phone])
        self.app = dict(
            id="mrreview",
            name="Mr Review",
            bundleIdentifier=publish.APP_ID,
            channels=[self.channel],
        )
        self.catalog = dict(schemaVersion=3, apps=[self.app])
        self.report = [
            dict(
                deviceName="Laptop",
                platform="mac",
                appBuild="1.0 (4)",
                api=API,
                lastSeen="yesterday",
            ),
            dict(
                deviceName="Phone",
                platform="ios",
                appBuild="1.0 (1) pr-714/100-2",
                api=API,
                lastSeen="today",
            ),
            dict(deviceName="Offline"),
            dict(deviceName="Other", api="mr-review-0011"),
        ]

        def mock(obj, key, **kwargs):
            return stack.enter_context(patch.object(obj, key, **kwargs))

        mock(service, "JOB", new=self.plist)
        mock(service, "local", side_effect=self.local)
        mock(service, "loaded", side_effect=lambda: self.running)
        mock(service, "prepare", return_value=self.root / service.BINARY)
        self.source = mock(release, "source_api", return_value=API)
        self.ipa = b"fixture"
        self.download = mock(urllib.request, "build_opener")
        self.download.return_value.open.side_effect = lambda *args, **kwargs: (
            io.BytesIO(self.ipa)
        )
        self.network = mock(release, "fetch", side_effect=self.fetch)
        mock(publish, "ensure_tools", return_value=base / "sparkle")
        mock(publish, "run", side_effect=self.tool)
        self.sign = mock(publish, "stage_release", side_effect=self.stage)
        mock(subprocess, "run", side_effect=self.launch)

    @staticmethod
    def feed_for(build):
        return f"""<rss xmlns:sparkle="{publish.NS[1:-1]}"><channel><item>
            <sparkle:version>{build}</sparkle:version>
            <enclosure url="{URL}MrReview-{build}.zip" length="3" sparkle:edSignature="test"/>
            </item></channel></rss>""".encode()

    def stage(self, destination, *args):
        destination.mkdir()
        (destination / "MrReview-5.zip").write_bytes(b"zip")
        (destination / "appcast.xml").write_bytes(self.feed_for(5))

    def tool(self, *args):
        if self.missing_signature and "--verify" in args:
            raise subprocess.CalledProcessError(1, "sign_update")

    def local(self, job, *args):
        if args[0] == "upgrade-api":
            self.assertFalse(self.running)
            self.assertEqual(args[1:], ("--from", self.stamp.read_text(), "--confirm"))
            self.events.append("upgrade")
            self.stamp.write_text(API)
            return ""
        self.assertTrue(self.running)
        if args[0] == "list":
            return json.dumps(self.plans)
        if args[0] == "read":
            self.assertEqual(args, ("read", "Plan", "--worktree", "test-worktree"))
            return json.dumps({"content": {"digest": "test", "pages": self.plan_pages}})
        if args[0] == "devices":
            return json.dumps(self.report)
        self.assertEqual(args, ("status",))
        return f"ready · API {service.installed_api(job)} · 1 plan"

    def launch(self, args, **kwargs):
        self.assertEqual(args[0], "launchctl")
        self.events.append(args[1])
        if args[1] == "bootstrap" and self.fail_start:
            raise subprocess.CalledProcessError(1, args)
        self.running = args[1] == "bootstrap"
        fcntl.flock(self.lock, fcntl.LOCK_EX if self.running else fcntl.LOCK_UN)

    def fetch(self, url, *, checksum=False):
        if url == release.FEED:
            return json.dumps(self.catalog).encode()
        if url == self.phone["manifestURL"]:
            return manifest(self.app, self.phone)
        if url.startswith("https://api.github.com/repos/kyleve/Stuff/releases/tags/"):
            return json.dumps(
                {
                    "assets": [
                        {
                            "browser_download_url": self.phone["ipaURL"],
                            "size": len(self.ipa),
                            "digest": "sha256:" + hashlib.sha256(self.ipa).hexdigest(),
                        }
                    ]
                }
            ).encode()
        if url == URL + "appcast.xml":
            return b"old" if self.fail_remote_feed else self.feed.read_bytes()
        self.assertEqual(url, URL + "MrReview-5.zip")
        self.assertTrue(checksum)
        return publish.digest(self.public / "MrReview-5.zip")

    def invoke(self, arguments, preview=False):
        flags = ["--commit", SHA, *arguments]
        if not preview:
            flags.append("--publish")
        release.release(self.root, release.options(flags), self.public)

    def test_preview_never_builds_publishes_or_stops(self):
        self.invoke(BOTH, preview=True)
        self.assertFalse((self.public.parent / "releases").exists())
        self.network.assert_not_called()
        self.sign.assert_not_called()
        self.assertEqual(self.events, [])

    def test_mac_only_retries_a_lost_feed_ack_without_rebuild_or_phone(self):
        self.fail_remote_feed = True
        self.channel["active"] = False
        with self.assertRaisesRegex(ValueError, "remote verification"):
            self.invoke(MAC)
        self.fail_remote_feed = False
        self.invoke(MAC)
        self.sign.assert_called_once()
        self.assertEqual(self.events, [])
        self.assertEqual(self.feed.read_bytes(), self.feed_for(5))
        self.assertIn("optional Mac update", self.log.getvalue())
        self.assertIn("comparison unknown", self.log.getvalue())
        self.assertIn("API update required", self.log.getvalue())

    def test_api_change_checks_installed_library_and_preserves_home(self):
        self.stamp.write_text("mr-review-0014")
        with self.assertRaisesRegex(ValueError, "requires --mac"):
            self.invoke(MAC)
        with self.assertRaisesRegex(ValueError, "Switch first"):
            self.invoke(BOTH + ["--confirm-read"])
        self.plan_pages = None
        with self.assertRaisesRegex(ValueError, "invalid review"):
            self.invoke(BOTH)
        self.plan_pages = []
        self.assertEqual(self.feed.read_bytes(), self.previous)
        self.assertEqual(self.events, ["bootout", "upgrade", "bootstrap"])
        with self.assertRaisesRegex(ValueError, "pending service switch"):
            self.invoke(MAC)
        self.assertEqual(self.feed.read_bytes(), self.previous)
        active = service.job_at(self.plist)
        self.assertEqual(service.storage(active), self.home)
        self.assertEqual(active["WorkingDirectory"], str(self.root))
        self.assertEqual(
            active["ProgramArguments"][1:], self.job["ProgramArguments"][1:]
        )
        self.invoke(BOTH)
        self.assertEqual(self.feed.read_bytes(), self.feed_for(5))
        self.assertIn("matches selected phone build", self.log.getvalue())
        self.sign.assert_called_once()

    def test_confirmed_read_cannot_follow_a_new_registration_after_interruption(self):
        self.plan_pages = None
        with self.assertRaisesRegex(ValueError, "invalid review"):
            self.invoke(BOTH)
        self.plan_pages = []
        with patch.object(publish, "activate", side_effect=OSError("interrupted")):
            with self.assertRaises(OSError):
                self.invoke(BOTH + ["--confirm-read"])
        self.stamp.with_name("identity.pem").write_bytes(b"replacement identity")
        with self.assertRaisesRegex(ValueError, "registration changed"):
            self.invoke(BOTH)
        self.assertEqual(self.feed.read_bytes(), self.previous)

    def test_one_time_transition_stops_for_separate_fresh_installation(self):
        self.stamp.write_text("mr-review-0011")
        with self.assertRaisesRegex(ValueError, "fresh installation"):
            self.invoke(BOTH)
        self.assertEqual(self.events, [])
        self.assertEqual(self.stamp.read_text(), "mr-review-0011")
        self.assertEqual(self.feed.read_bytes(), self.previous)
        new = service.replacement(self.job, self.root)
        new["EnvironmentVariables"]["MR_REVIEW_HOME"] += "-fresh"
        self.plist.write_bytes(plistlib.dumps(new))
        home = service.storage(new)
        (home / "registration").mkdir(parents=True)
        (home / "registration/build").write_text(API)
        (home / "registration/identity.pem").write_bytes(b"fresh identity")
        with (home / "owner.lock").open("wb") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            self.invoke(BOTH)
        self.assertEqual(self.feed.read_bytes(), self.feed_for(5))
        self.assertEqual(self.stamp.read_text(), "mr-review-0011")

    def test_service_only_accepts_an_empty_plan_catalog(self):
        self.plans = []
        self.invoke(["--service"])
        self.assertEqual(self.events, ["bootout", "bootstrap"])

    def test_service_only_accepts_a_library_paused_for_maintenance(self):
        self.plans = [{"series": "Paused", "issue": "Paused", "maintenance": True}]
        self.invoke(["--service"])
        self.assertEqual(self.events, ["bootout", "bootstrap"])

    def test_unreadable_catalog_can_retry_without_another_restart(self):
        self.plans = [{"series": "Broken", "issue": "Unreadable"}]
        with self.assertRaisesRegex(ValueError, "no readable plan"):
            self.invoke(BOTH)
        self.assertEqual(self.feed.read_bytes(), self.previous)
        self.plans.append({"series": "Plan", "worktree": "test-worktree"})
        self.invoke(BOTH)
        self.assertEqual(self.events, ["bootout", "bootstrap"])
        self.assertEqual(self.feed.read_bytes(), self.feed_for(5))

    def test_interrupted_service_only_retries_bootstrap_without_advancing_api(self):
        self.fail_start = True
        with self.assertRaises(subprocess.CalledProcessError):
            self.invoke(["--service"])
        self.fail_start = False
        self.invoke(["--service"])
        self.assertEqual(self.events, ["bootout", "bootstrap", "bootstrap"])
        self.assertEqual(self.feed.read_bytes(), self.previous)
        self.network.assert_not_called()

    def test_failed_or_retired_phone_channel_cannot_switch(self):
        self.stamp.write_text("mr-review-0011")
        self.channel["buildStatus"] = {"state": "failed", "sha": SHA}
        self.phone["sha"] = "b" * 40
        with self.assertRaisesRegex(ValueError, "different commit"):
            self.invoke(BOTH)
        self.phone["sha"] = SHA
        self.channel["active"] = False
        with self.assertRaisesRegex(ValueError, "No active"):
            self.invoke(BOTH)
        self.channel["active"] = True
        self.assertEqual(self.events, [])
        self.sign.assert_not_called()

    def test_missing_signature_and_changed_source_stop_before_switch(self):
        self.missing_signature = True
        with self.assertRaises(subprocess.CalledProcessError):
            self.invoke(BOTH)
        self.missing_signature = False
        self.source.side_effect = [API, ValueError("changed source")]
        with self.assertRaisesRegex(ValueError, "changed source"):
            self.invoke(BOTH)
        self.assertEqual(self.events, [])
        self.assertEqual(self.feed.read_bytes(), self.previous)

    def test_source_drift_during_signing_requires_a_new_archive_on_retry(self):
        self.source.side_effect = [API, API, ValueError("changed during signing")]
        with self.assertRaisesRegex(ValueError, "during signing"):
            self.invoke(MAC)
        self.source.side_effect = None
        self.invoke(MAC)
        self.assertEqual(self.sign.call_count, 2)

    def test_source_drift_during_service_build_requires_rebuild_on_retry(self):
        self.source.side_effect = [API, ValueError("changed during build")]
        with patch.object(service, "prepare", wraps=service.prepare) as build:
            with self.assertRaisesRegex(ValueError, "during build"):
                self.invoke(["--service"])
            self.assertEqual(self.events, [])
            self.source.side_effect = None
            self.invoke(["--service"])
            self.assertEqual(build.call_count, 2)

    def test_phone_only_uses_existing_manifest_and_checks_exact_bytes(self):
        self.invoke(["--phone"])
        self.network.side_effect = [json.dumps(self.catalog).encode(), b"invalid"]
        with self.assertRaisesRegex(ValueError, "manifest"):
            self.invoke(["--phone"])
        self.sign.assert_not_called()
        self.assertEqual(self.events, [])

    def test_missing_or_replaced_phone_archive_cannot_switch(self):
        self.download.return_value.open.side_effect = FileNotFoundError("retired")
        with self.assertRaises(FileNotFoundError):
            self.invoke(BOTH)
        self.assertEqual(self.events, [])
        self.download.return_value.open.side_effect = lambda *args, **kwargs: (
            io.BytesIO(self.ipa)
        )
        self.invoke(["--phone"])
        self.ipa = b"other signed bytes under the same URL"
        with self.assertRaisesRegex(ValueError, "replaced"):
            self.invoke(["--phone"])

    def test_phone_redirect_only_accepts_the_https_release_host(self):
        handler = release.AssetRedirect()
        request = urllib.request.Request(self.phone["ipaURL"])
        for url in (
            "http://release-assets.githubusercontent.com/file",
            "https://other.example/file",
        ):
            with self.assertRaisesRegex(ValueError, "redirect"):
                handler.redirect_request(request, None, 302, "", {}, url)

    def test_source_replacement_cannot_execute_a_review_checkout(self):
        with self.assertRaisesRegex(ValueError, "separate"):
            service.replacement(self.job, self.checkout)

    def test_mismatched_job_after_prepare_cannot_activate(self):
        self.plan_pages = None
        with self.assertRaisesRegex(ValueError, "invalid review"):
            self.invoke(BOTH)
        self.plan_pages = []
        self.plist.write_bytes(plistlib.dumps(self.job))
        with self.assertRaisesRegex(ValueError, "Installed service changed"):
            self.invoke(BOTH + ["--confirm-read"])
        self.assertEqual(self.feed.read_bytes(), self.previous)

    def test_tampered_staged_archive_stays_unadvertised(self):
        self.plan_pages = None
        with self.assertRaisesRegex(ValueError, "invalid review"):
            self.invoke(BOTH)
        self.plan_pages = []
        (self.public / "MrReview-5.zip").write_bytes(b"bad")
        with self.assertRaisesRegex(ValueError, "Staged files changed"):
            self.invoke(BOTH + ["--confirm-read"])
        self.assertEqual(self.feed.read_bytes(), self.previous)


class Launcher(unittest.TestCase):
    def test_preview_and_installed_cli_from_an_unrelated_directory(self):
        # Use the real wrapper and a disposable trusted installation with
        # its own Git index. No actual launchd job, service or keys are used.
        repo = tuist_directory().parent
        with tempfile.TemporaryDirectory() as temp:
            home = Path(temp).resolve()
            root = home / "trusted"
            checkout = home / "untrusted"
            checkout.mkdir()
            files = ["mr-review", "Tools/repository.rb", "MrReview/Tools/launcher.rb"]
            files += [
                "MrReview/Tools/MacUpdates/" + name
                for name in (
                    "release.py",
                    "release_service.py",
                    "publish.py",
                    "sparkle_tools.py",
                )
            ]
            for file in files:
                (root / file).parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(repo / file, root / file)
            api = root / "MrReview/API/Sources/MrReviewAPI/ReviewContent.swift"
            api.parent.mkdir(parents=True)
            api.write_text(
                'public enum ReviewBuild { public static let id = "mr-review-0013" }'
            )
            # Do not inherit a hook's staging index or the calling repo's overrides.
            env = {k: v for k, v in os.environ.items() if not k.startswith("GIT_")}
            env.update(HOME=str(home), GIT_CONFIG_NOSYSTEM="1")

            def git(*args):
                return subprocess.check_output(
                    ["git", *args], cwd=root, env=env, text=True
                ).strip()

            git("init", "-q")
            git("add", ".")
            git(
                "-c",
                "user.name=Fixture",
                "-c",
                "user.email=test@example.invalid",
                "commit",
                "-qm",
                "Fixture",
            )
            commit = git("rev-parse", "HEAD")
            old = home / "installed"
            binary = old / service.BINARY
            binary.parent.mkdir(parents=True)
            binary.write_text(
                '#!/bin/sh\nprintf "%s\\n" "$PWD" "$MR_REVIEW_HOME" "$@"\nexit 17\n'
            )
            binary.chmod(0o700)
            job = {
                "Label": service.LABEL,
                "WorkingDirectory": str(old),
                "ProgramArguments": [str(binary), str(checkout), "serve"],
                "EnvironmentVariables": {"MR_REVIEW_HOME": str(home / "private")},
            }
            file = home / "Library/LaunchAgents" / (service.LABEL + ".plist")
            file.parent.mkdir(parents=True)
            file.write_bytes(plistlib.dumps(job))
            file.chmod(0o600)
            stamp = service.storage(job) / "registration/build"
            stamp.parent.mkdir(parents=True)
            stamp.write_text(API)

            def command(*args):
                return subprocess.run(
                    [root / "mr-review", *args],
                    cwd=checkout,
                    env=env,
                    capture_output=True,
                    text=True,
                )

            preview = ["release", "--commit", commit, "--service"]
            result = command(*preview)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("Preview only", result.stdout)
            self.assertFalse(
                (home / "Library/Application Support/MrReviewUpdates").exists()
            )
            self.assertNotEqual(
                command("--checkout", str(checkout), *preview).returncode, 0
            )
            api.write_text("changed")
            self.assertIn("clean source", command(*preview).stderr)
            result = command("installed", "devices")
            self.assertEqual(result.returncode, 17, result.stderr)
            self.assertEqual(
                result.stdout.splitlines(),
                [str(old), str(home / "private"), str(checkout), "devices"],
            )
