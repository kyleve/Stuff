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
VOLUME = "002F761D-4EE7-4B76-B6EA-0BC101DCCF91:16777233"
RECOVER = ["--service", "--recover-volume", VOLUME]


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
        self.offline_status = f"stopped · API {API} · 1 plan"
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
            manifestURL=manifest_url(release.FEED, "mrreview", "main", identity),
            ipaURL=asset_url("kyleve/Stuff", "mrreview", "main", identity),
        )
        self.channel = dict(name="main", active=True, releases=[self.phone])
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
                appBuild="1.0 (1) main/100-2",
                api=API,
                lastSeen="today",
            ),
            dict(deviceName="Offline"),
            dict(deviceName="Other", api="mr-review-0011"),
        ]

        def mock(obj, key, **kwargs):
            return stack.enter_context(patch.object(obj, key, **kwargs))

        mock(publish, "HOME", new=self.public.parent)
        mock(service, "JOB", new=self.plist)
        self.server = base / "Applications/Mr Review Server.app"
        mock(service, "SERVER_APP", new=self.server)
        mock(service, "local", side_effect=self.local)
        self.check_loaded = service.loaded
        mock(
            service,
            "loaded",
            side_effect=lambda expected=None, process_id=None: self.running,
        )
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
        if not self.running and args == ("status",):
            self.assertEqual(
                job["ProgramArguments"][0], str(self.root / service.BINARY)
            )
            self.assertEqual(service.storage(job), self.home)
            self.assertEqual(job["EnvironmentVariables"][service.VOLUME], VOLUME)
            self.assertEqual(service.job_at(self.plist), self.job)
            self.events.append("verify")
            return self.offline_status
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
        if args == ("admin", "status"):
            self.assertEqual(job["Label"], service.SERVER_LABEL)
            return json.dumps(
                dict(processID=537, api=service.installed_api(job), ready=True)
            )
        self.assertEqual(args, ("status",))
        return f"ready · API {service.installed_api(job)} · 1 plan"

    def launch(self, args, **kwargs):
        if args[0] == "/usr/bin/codesign":
            self.assertEqual(args[-1], self.server)
            self.assertIn("--verify", args)
            self.assertIn("--strict", args)
            self.assertIn("--deep", args)
            self.assertIn(service.SERVER_ID, args[args.index("-R") + 1])
            return subprocess.CompletedProcess(args, int(self.missing_signature))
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

    def test_pre_move_job_upgrades_only_from_a_trusted_installation(self):
        previous = self.old / "MrReview/Tools/.build/debug/mr-review"
        previous.parent.mkdir(parents=True)
        (self.old / service.BINARY).rename(previous)
        self.job["ProgramArguments"][0] = str(previous)
        self.plist.write_bytes(plistlib.dumps(self.job))

        updated = service.replacement(service.job_at(self.plist), self.root)
        self.assertEqual(
            updated["ProgramArguments"][0], str(self.root / service.BINARY)
        )
        self.assertEqual(service.storage(updated), self.home)

        outside = self.checkout / "mr-review"
        previous.rename(outside)
        previous.symlink_to(outside)
        self.job["ProgramArguments"][0] = str(outside)
        self.plist.write_bytes(plistlib.dumps(self.job))
        with self.assertRaisesRegex(ValueError, "trusted installation"):
            service.job_at(self.plist)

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
        receipt = next((self.public.parent / "releases").glob("*/release.json"))
        self.assertNotIn("recover_volume", json.loads(receipt.read_text())["selection"])

    def install_server(self, commit=SHA):
        self.plist.unlink()
        helper = self.server / service.HELPER
        helper.parent.mkdir(parents=True)
        helper.write_bytes(b"signed helper")
        helper.chmod(0o700)
        info = {
            "CFBundleIdentifier": service.SERVER_ID,
            "CFBundleExecutable": "MrReviewServer",
            "MRReviewCommit": commit,
        }
        (self.server / "Contents/Info.plist").write_bytes(plistlib.dumps(info))
        resources = self.server / "Contents/Resources"
        resources.mkdir()
        agent = self.server / service.AGENT
        agent.parent.mkdir(parents=True)
        job = dict(
            self.job,
            Label=service.SERVER_LABEL,
            BundleProgram=service.HELPER,
            ProgramArguments=[
                str(helper),
                str(self.checkout),
                "serve",
                "--port",
                "8787",
            ],
            WorkingDirectory=str(resources),
            EnvironmentVariables={
                **self.job["EnvironmentVariables"],
                service.VOLUME: VOLUME,
                "MR_REVIEW_COMMIT": commit,
            },
        )
        agent.write_bytes(plistlib.dumps(job))
        return job

    def stage_upgrade(self):
        from Apple.Apps.MrReview.Tools.ServerApp import install, switch

        self.install_server(commit="b" * 40)
        self.plans[0]["id"] = "item"
        self.report[0]["id"] = "laptop"
        self.report[1]["id"] = "phone"
        self.report = self.report[:2]
        self.source.return_value = "mr-review-0014"
        self.before_advance = None
        self.after_advance = None
        self.after_start = None

        def stage(root, work, job, commit):
            self.assertTrue(self.running)
            self.assertTrue((self.public / "MrReview-5.zip").exists())
            self.assertTrue(self.network.called)
            self.events.append("trial")
            bundle = work / self.server.name
            shutil.copytree(self.server, bundle)
            for path in (bundle / service.AGENT, bundle / "Contents/Info.plist"):
                info = plistlib.loads(path.read_bytes())
                if path.name == "Info.plist":
                    info["MRReviewCommit"] = commit
                else:
                    info["EnvironmentVariables"]["MR_REVIEW_COMMIT"] = commit
                path.write_bytes(plistlib.dumps(info))
            (bundle / service.HELPER).write_bytes(b"next helper")
            return bundle

        def stop(job):
            self.assertTrue(self.running)
            self.events.append("stop")
            self.running = False
            fcntl.flock(self.lock, fcntl.LOCK_UN)

        def start(job):
            self.assertFalse(self.running)
            self.events.append("start")
            self.running = True
            fcntl.flock(self.lock, fcntl.LOCK_EX)
            if self.after_start:
                self.after_start()

        def local(job, *args):
            if args[0] != "upgrade-api":
                return self.local(job, *args)
            self.assertFalse(self.running)
            self.assertEqual(args[1:], ("--from", API, "--confirm"))
            self.assertEqual(job["MRReviewCommit"], SHA)
            self.assertEqual(
                (self.server / service.HELPER).read_bytes(), b"next helper"
            )
            (backup,) = self.public.parent.glob(
                "releases/*/server-backup-*/registration/registration/build"
            )
            self.assertEqual(backup.read_text(), API)
            self.events.append("upgrade")
            if self.before_advance:
                self.before_advance()
            self.stamp.write_text("mr-review-0014")
            if self.after_advance:
                self.after_advance()
            return ""

        service.local.side_effect = local
        for module, name, effect in (
            (install, "stage_server", stage),
            (switch, "start", start),
            (switch, "stop", stop),
        ):
            manager = patch.object(module, name, side_effect=effect)
            manager.start()
            self.addCleanup(manager.stop)

    def test_signed_upgrade_waits_for_both_apps_and_uses_the_new_helper(self):
        self.stage_upgrade()
        self.invoke(BOTH, preview=True)
        self.assertEqual(self.events, [])
        self.channel["active"] = False
        with self.assertRaisesRegex(ValueError, "No active"):
            self.invoke(BOTH)
        self.assertEqual(self.events, [])
        self.channel["active"] = True
        self.invoke(BOTH)
        self.invoke(BOTH)
        self.assertEqual(self.events, ["trial", "stop", "upgrade", "start"])
        self.assertEqual(self.feed.read_bytes(), self.feed_for(5))
        self.assertFalse((self.public.parent / "pending-switch").exists())

    def test_release_rotates_verified_backups_only_after_activation(self):
        from Apple.Apps.MrReview.Tools.ServerApp import switch

        self.stage_upgrade()
        backups = []
        for number in range(3):
            folder = self.public.parent / f"server-backup-{number}"
            folder.mkdir(mode=0o700)
            shutil.copytree(self.home, folder / "registration")
            (folder / "previous.bundle").mkdir()
            switch.rotate_backups(self.home, completed=folder)
            backups.append(folder)
        self.fail_remote_feed = True
        with self.assertRaisesRegex(ValueError, "remote verification failed"):
            self.invoke(BOTH)
        self.assertTrue((self.public.parent / "pending-switch").exists())
        self.assertTrue(all(folder.exists() for folder in backups))
        self.fail_remote_feed = False
        self.invoke(BOTH)
        self.assertFalse(backups[0].exists())
        self.assertTrue(all(folder.exists() for folder in backups[1:]))
        (latest,) = self.public.parent.glob("releases/*/server-backup-*")
        self.assertTrue((latest / "previous.bundle").exists())
        self.assertTrue((latest / switch.BACKUP_RECEIPT).exists())

    def test_incompatible_store_restarts_only_the_previous_server(self):
        self.stage_upgrade()

        def reject():
            raise ValueError("cannot decode")

        self.before_advance = reject
        with self.assertRaisesRegex(ValueError, "cannot decode"):
            self.invoke(BOTH)
        self.assertTrue(self.running)
        self.assertEqual(self.stamp.read_text(), API)
        self.assertEqual(service.installed_job()["MRReviewCommit"], "b" * 40)
        self.assertEqual(self.feed.read_bytes(), self.previous)

    def test_interrupted_bundle_exchange_recovers_even_if_the_download_retires(self):
        self.stage_upgrade()

        # Simulate a loss of power when the new binary is in place but
        # nothing has written the API stamp. No live process survives.
        def interrupted():
            self.stamp.rename(self.stamp.with_name("unavailable"))
            raise TimeoutError("interrupted")

        self.before_advance = interrupted
        with self.assertRaises(FileNotFoundError):
            self.invoke(BOTH)
        self.stamp.with_name("unavailable").rename(self.stamp)
        self.assertFalse(self.running)
        self.channel["active"] = False
        with self.assertRaisesRegex(ValueError, "No active"):
            self.invoke(BOTH)
        self.assertTrue(self.running)
        self.assertEqual(service.installed_job()["MRReviewCommit"], "b" * 40)
        self.assertEqual(self.stamp.read_text(), API)
        self.assertEqual(self.feed.read_bytes(), self.previous)

    def test_lost_upgrade_response_resumes_without_restoring_an_old_registration(self):
        self.stage_upgrade()

        def lost():
            raise TimeoutError("lost reply")

        self.after_advance = lost
        with self.assertRaisesRegex(TimeoutError, "lost reply"):
            self.invoke(BOTH)
        self.assertFalse(self.running)
        self.assertEqual(self.feed.read_bytes(), self.previous)
        self.channel["active"] = False
        with self.assertRaisesRegex(ValueError, "No active"):
            self.invoke(BOTH)
        self.assertTrue(self.running)
        self.assertEqual(self.feed.read_bytes(), self.previous)
        self.channel["active"] = True
        self.invoke(BOTH)
        self.assertEqual(self.events, ["trial", "stop", "upgrade", "start"])
        self.assertEqual(self.stamp.read_text(), "mr-review-0014")
        self.assertEqual(self.feed.read_bytes(), self.feed_for(5))

    def test_late_revocation_keeps_the_new_registration_and_blocks_activation(self):
        self.stage_upgrade()
        self.after_start = lambda: self.report.pop()
        for _ in range(2):
            with self.assertRaisesRegex(ValueError, "device grants"):
                self.invoke(BOTH)
        self.assertEqual(self.events, ["trial", "stop", "upgrade", "start"])
        self.assertEqual(self.stamp.read_text(), "mr-review-0014")
        self.assertEqual(len(self.report), 1)
        self.assertEqual(self.feed.read_bytes(), self.previous)

    def test_downgrade_never_stops_the_live_service(self):
        self.stage_upgrade()
        self.stamp.write_text("mr-review-0015")
        with self.assertRaisesRegex(ValueError, "Only forward"):
            self.invoke(BOTH)
        self.assertEqual(self.events, [])

    def test_signed_server_uses_its_helper_and_verifies_without_a_switch(self):
        job = self.install_server()
        with patch.dict(os.environ, {service.VOLUME: "wrong"}):
            argv, options = service.command(service.installed_job(), "status")
        self.assertEqual(argv, [*job["ProgramArguments"][:2], "status"])
        self.assertEqual(options["cwd"], job["WorkingDirectory"])
        self.assertEqual(options["env"][service.VOLUME], VOLUME)
        self.assertEqual(service.storage(service.installed_job()), self.home)
        self.invoke(["--service"], preview=True)
        self.assertFalse((self.public.parent / "releases").exists())
        self.plans = [{"series": "Broken", "issue": "Unreadable"}]
        with self.assertRaisesRegex(ValueError, "no readable plan"):
            self.invoke(["--service"])
        self.plans = [{"series": "Plan", "worktree": "test-worktree"}]
        self.invoke(["--service"])
        self.assertFalse((self.public.parent / "pending-switch").exists())
        self.assertFalse(self.plist.exists())
        self.assertEqual(self.events, [])
        service.prepare.assert_not_called()
        self.network.assert_not_called()

    def test_mismatched_server_blocks_service_only_and_allows_reader_updates(self):
        self.install_server(commit="b" * 40)
        with self.assertRaisesRegex(ValueError, "selected commit"):
            self.invoke(BOTH)
        with self.assertRaisesRegex(ValueError, "legacy login job"):
            self.invoke(RECOVER)
        self.network.assert_not_called()
        self.invoke(MAC)
        self.assertEqual(self.feed.read_bytes(), self.feed_for(5))
        self.assertEqual(self.events, [])

    def test_replaced_helper_cannot_complete_an_interrupted_verification(self):
        self.install_server()
        self.plan_pages = None
        with self.assertRaisesRegex(ValueError, "invalid review"):
            self.invoke(BOTH)
        self.plan_pages = []
        (self.server / service.HELPER).write_bytes(b"other signed helper")
        with self.assertRaisesRegex(ValueError, "app or registration changed"):
            self.invoke(BOTH)
        self.assertEqual(self.feed.read_bytes(), self.previous)
        self.assertEqual(self.events, [])

    def test_conflicting_or_invalid_server_installations_fail_closed(self):
        job = self.install_server()
        self.plist.write_bytes(plistlib.dumps(self.job))
        with self.assertRaisesRegex(ValueError, "both Mr Review Server"):
            self.invoke(BOTH)
        with self.assertRaisesRegex(ValueError, "separately"):
            service.switch(self.root, self.public.parent, API, API)
        self.plist.unlink()
        self.missing_signature = True
        with self.assertRaisesRegex(ValueError, "app signature"):
            self.invoke(BOTH)
        self.missing_signature = False
        job["EnvironmentVariables"]["MR_REVIEW_COMMIT"] = "b" * 40
        (self.server / service.AGENT).write_bytes(plistlib.dumps(job))
        with self.assertRaisesRegex(ValueError, "signed Mr Review Server helper"):
            self.invoke(BOTH)
        job["EnvironmentVariables"]["MR_REVIEW_COMMIT"] = SHA
        job["ProgramArguments"][0] = str(self.checkout / "mr-review")
        (self.server / service.AGENT).write_bytes(plistlib.dumps(job))
        with self.assertRaisesRegex(ValueError, "signed Mr Review Server helper"):
            self.invoke(BOTH)
        self.network.assert_not_called()
        self.assertEqual(self.events, [])

    def test_service_management_job_must_match_the_signed_helper(self):
        job = self.install_server()
        lines = [
            "path = (submitted by smd.338)",
            "managed_by = com.apple.xpc.ServiceManagement",
            "state = running",
            "pid = 537",
            f"MR_REVIEW_COMMIT => {SHA}",
            f"parent bundle identifier = {service.SERVER_ID}",
            f"program identifier = {service.HELPER} (mode: 2)",
            f"working directory = {job['WorkingDirectory']}",
            "arguments = {",
            *job["ProgramArguments"],
            "}",
        ]
        process = subprocess.CompletedProcess([], 0, stdout="\n".join(lines))
        with (
            patch.object(service, "installed_job", return_value=job),
            patch.object(service, "loaded", self.check_loaded),
            patch.object(subprocess, "run", return_value=process) as launch,
        ):
            service.ready(job, API)
            self.assertEqual(
                launch.call_args.args[0],
                ["launchctl", "print", service.DOMAIN + "/" + service.SERVER_LABEL],
            )
            process.stdout = "\n".join(lines).replace(SHA, "b" * 40)
            with self.assertRaisesRegex(ValueError, "commit differs"):
                service.ready(job, API)
            process.stdout = "\n".join(lines).replace("pid = 537", "pid = 999")
            with self.assertRaisesRegex(ValueError, "does not own"):
                service.ready(job, API)
            process.stdout = "\n".join(lines).replace("8787", "9090")
            with self.assertRaisesRegex(ValueError, "arguments differ"):
                self.check_loaded()
            process.stdout = "\n".join(lines).replace(service.SERVER_ID, "other")
            with self.assertRaisesRegex(ValueError, "differs from the installed"):
                self.check_loaded()

    def test_recovery_never_stops_an_owner_or_advances_the_api(self):
        with self.assertRaisesRegex(ValueError, "unloaded job"):
            self.invoke(RECOVER)
        self.running = False  # A separate process still owns the lock.
        with self.assertRaisesRegex(ValueError, "stopped service"):
            self.invoke(RECOVER)
        self.stamp.write_text("mr-review-0014")
        with self.assertRaisesRegex(ValueError, "same current API"):
            self.invoke(RECOVER)
        self.assertEqual(self.events, [])
        self.assertEqual(service.job_at(self.plist), self.job)

    def test_ordinary_switch_still_requires_a_ready_service(self):
        self.running = False
        fcntl.flock(self.lock, fcntl.LOCK_UN)
        with self.assertRaisesRegex(ValueError, "login service"):
            self.invoke(["--service"])
        self.assertEqual(self.events, [])
        self.assertEqual(service.job_at(self.plist), self.job)

    def test_recovery_preflights_offline_and_resumes_without_another_switch(self):
        self.running = False
        fcntl.flock(self.lock, fcntl.LOCK_UN)
        original = self.plist.read_bytes()
        stopped = self.offline_status
        self.offline_status = "stopped · API mr-review-0014 · 1 plan"
        with self.assertRaisesRegex(ValueError, "stopped registration"):
            self.invoke(RECOVER)
        self.assertEqual(self.plist.read_bytes(), original)
        self.assertFalse((self.public.parent / "pending-switch").exists())
        self.offline_status = stopped
        self.fail_start = True
        with self.assertRaises(subprocess.CalledProcessError):
            self.invoke(RECOVER)
        self.fail_start = False
        self.invoke(RECOVER)
        self.assertEqual(self.events, ["verify", "verify", "bootstrap", "bootstrap"])
        self.assertEqual(self.feed.read_bytes(), self.previous)
        self.network.assert_not_called()
        installed = service.job_at(self.plist)
        self.assertEqual(
            installed["ProgramArguments"][1:], self.job["ProgramArguments"][1:]
        )
        successor = service.replacement(installed, self.old)
        with patch.dict(os.environ, {service.VOLUME: "untrusted"}):
            _, old = service.command(self.job, "status")
            _, new = service.command(successor, "status")
            self.assertNotIn(service.VOLUME, old["env"])
            self.assertEqual(new["env"][service.VOLUME], VOLUME)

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

    def test_main_survives_retired_preview_and_preview_never_falls_back(self):
        preview = dict(name="pr-714", active=False, releases=[])
        self.app["channels"].insert(0, preview)
        self.invoke(["--phone"])
        with self.assertRaisesRegex(ValueError, "No active pr-714"):
            self.invoke(["--phone", "--phone-channel", "pr-714"])
        self.phone["sha"] = "b" * 40
        with self.assertRaisesRegex(ValueError, "different commit"):
            self.invoke(["--phone"])

    def test_preview_uses_its_own_manifest_and_resume_record(self):
        self.invoke(["--phone"])
        channel = "pr-123"
        build = self.phone["id"]
        self.phone.update(
            manifestURL=manifest_url(release.FEED, "mrreview", channel, build),
            ipaURL=asset_url("kyleve/Stuff", "mrreview", channel, build),
        )
        self.channel.update(name=channel)
        self.invoke(["--phone", "--phone-channel", channel])
        records = [
            json.loads(file.read_text())
            for file in self.public.parent.glob("releases/*/release.json")
        ]
        self.assertCountEqual(
            [(item["selection"]["phone_channel"], item["phone"]) for item in records],
            [("main", "main/100-2"), (channel, "pr-123/100-2")],
        )

    def test_pending_historical_phone_receipt_requires_explicit_matching_preview(self):
        channel = "pr-714"
        args = ["--phone", "--phone-channel", channel]
        identity = self.phone["id"]
        self.phone.update(
            manifestURL=manifest_url(release.FEED, "mrreview", channel, identity),
            ipaURL=asset_url("kyleve/Stuff", "mrreview", channel, identity),
        )
        self.channel.update(name=channel)
        self.invoke(args)
        (path,) = self.public.parent.glob("releases/*/release.json")
        old = json.loads(path.read_text())
        del old["selection"]["phone_channel"]
        key = hashlib.sha256(
            json.dumps(old["selection"], sort_keys=True).encode()
        ).hexdigest()
        old_path = path.parent.parent / key / "release.json"
        old_path.parent.mkdir()
        old_path.write_text(json.dumps(old))
        pending = self.public.parent / "pending-switch"
        pending.write_text(key)
        with self.assertRaisesRegex(ValueError, "pending service switch"):
            self.invoke(["--phone"])
        self.invoke(args)
        self.assertFalse(pending.exists())

    def test_rejects_invalid_channels_before_reading_the_catalog(self):
        for args in (
            ["--phone", "--phone-channel", "pr-0"],
            ["--service", "--phone-channel", "main"],
        ):
            with self.assertRaises(SystemExit):
                self.invoke(args)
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
            files = [
                "mr-review",
                "Tools/repository.rb",
                "Apple/Apps/MrReview/Tools/launcher.rb",
            ]
            files += [
                "Apple/Apps/MrReview/Tools/MacUpdates/" + name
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
            api = (
                root / "Apple/Apps/MrReview/API/Sources/MrReviewAPI/ReviewContent.swift"
            )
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
            result = command(*preview, "--recover-volume", VOLUME)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("Recover the stopped service", result.stdout)
            for value in [VOLUME.lower(), VOLUME + "0x", VOLUME.split(":")[0] + ":0"]:
                result = command(*preview, "--recover-volume", value)
                self.assertEqual(result.returncode, 2)
                self.assertIn("uppercase volume UUID", result.stderr)
            result = command(*preview, "--recover-volume", VOLUME, "--phone")
            self.assertEqual(result.returncode, 2)
            self.assertIn("requires --service alone", result.stderr)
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
            (home / "Applications/Mr Review Server.app").mkdir(parents=True)
            result = command("installed", "devices")
            self.assertEqual(result.returncode, 1)
            self.assertEqual(result.stdout, "")
            self.assertIn("both Mr Review Server", result.stderr)
