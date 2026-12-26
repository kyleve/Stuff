from contextlib import redirect_stderr, redirect_stdout
from dataclasses import replace
import io
from pathlib import Path
import plistlib
import subprocess
import tempfile
import unittest
from unittest.mock import Mock, patch
import zipfile

from Tools.InstallerKit.Distribution.Sources.circleci_archive import (
    main,
    prepare,
    stage,
)
from Tools.InstallerKit.Distribution.Tests.Fixtures.archives import (
    archive_request,
    pull_request,
    write_archive,
)


class CircleCIArchiveTests(unittest.TestCase):
    def test_invalid_request_values_fail_before_processes(self):
        for change in (
            {"sha": "main"},
            {"repository": "../other"},
            {"app_id": "missing"},
            {"channel": "pr-1; touch /tmp/file"},
            {"run": "0"},
            {"attempt": "bad"},
            {"feed_url": "http://example.org/updates.json"},
        ):
            with self.subTest(change=change), self.assertRaises(ValueError):
                replace(archive_request(), **change)

    def test_checkout_uses_the_exact_current_commit_and_separate_arguments(self):
        request = archive_request()
        fetch = Mock(
            side_effect=[
                {"private": False, "full_name": request.repository},
                {**pull_request(), "labels": [{"name": "installable:where"}]},
            ]
        )
        run = Mock(
            return_value=subprocess.CompletedProcess([], 0, stdout=request.sha + "\n")
        )
        with tempfile.TemporaryDirectory(prefix="archive ü ") as temporary:
            source = Path(temporary) / "source with spaces"
            prepare(request, source, fetch, run)
            commands = [call.args[0] for call in run.call_args_list]
            self.assertEqual(
                commands[0][-2:], ["https://github.com/fixture/Stuff.git", str(source)]
            )
            self.assertEqual(commands[1][-2:], ["origin", request.sha])
            self.assertEqual(commands[2][-3:], ["checkout", "--detach", request.sha])
            self.assertIn("core.hooksPath=/dev/null", commands[2])

    def test_only_a_valid_different_main_sha_skips_checkout(self):
        request = replace(archive_request(), channel="main")
        for head in ("b" * 40, "", "main", None, 1):
            with self.subTest(head=head), tempfile.TemporaryDirectory() as temporary:
                fetch = Mock(
                    side_effect=[
                        {"private": False, "full_name": request.repository},
                        {"object": {"sha": head}},
                    ]
                )
                run = Mock()
                source = Path(temporary) / "source"
                if head == "b" * 40:
                    self.assertFalse(prepare(request, source, fetch, run))
                else:
                    with self.assertRaisesRegex(ValueError, "invalid main commit SHA"):
                        prepare(request, source, fetch, run)
                run.assert_not_called()
                self.assertFalse(source.exists())

    def test_stale_unlabeled_forked_or_conflicted_requests_never_checkout_code(self):
        request = archive_request()
        original = pull_request()
        for value in (
            {**original, "labels": []},
            {**original, "labels": [{"name": "installable:mrreview"}]},
            {**original, "state": "closed"},
            {**original, "mergeable": False},
            {
                **original,
                "head": {"sha": "b" * 40, "repo": {"full_name": request.repository}},
            },
            {
                **original,
                "head": {"sha": request.sha, "repo": {"full_name": "fork/Stuff"}},
            },
        ):
            with self.subTest(value=value), tempfile.TemporaryDirectory() as temporary:
                run = Mock()
                fetch = Mock(
                    side_effect=[
                        {"private": False, "full_name": request.repository},
                        value,
                    ]
                )
                with self.assertRaises(ValueError):
                    prepare(request, Path(temporary) / "source", fetch, run)
                run.assert_not_called()

    def test_prepare_command_emits_skip_marker_only_for_a_superseded_main(self):
        request = replace(archive_request(), channel="main")
        environment = {
            "INSTALLER_REPOSITORY": request.repository,
            "INSTALLER_APP_ID": request.app_id,
            "INSTALLER_BUILD_SHA": request.sha,
            "INSTALLER_CHANNEL": request.channel,
            "INSTALLER_RUN": request.run,
            "INSTALLER_ATTEMPT": request.attempt,
            "INSTALLER_FEED_URL": request.feed_url,
        }
        for result, expected in ((False, 0), (True, 0), (ValueError("bad ref"), 1)):
            with (
                self.subTest(result=result),
                tempfile.TemporaryDirectory() as temporary,
                patch.dict("os.environ", environment, clear=True),
                patch(
                    "Tools.InstallerKit.Distribution.Sources.circleci_archive.prepare",
                    side_effect=[result],
                ),
                redirect_stderr(io.StringIO()),
                redirect_stdout(io.StringIO()),
            ):
                marker = Path(temporary) / "superseded-main"
                code = main(
                    [
                        "prepare",
                        str(Path(temporary) / "source"),
                        "--superseded-marker",
                        str(marker),
                    ]
                )
                self.assertEqual(code, expected)
                if result is False:
                    self.assertEqual(marker.read_text(), request.sha + "\n")
                else:
                    self.assertFalse(marker.exists())

    def test_wrong_or_private_repository_never_checks_out_code(self):
        for repository in (
            {"private": True, "full_name": "fixture/Stuff"},
            {"private": False, "full_name": "other/Stuff"},
        ):
            with (
                self.subTest(repository=repository),
                tempfile.TemporaryDirectory() as temporary,
            ):
                run = Mock()
                with self.assertRaises(ValueError):
                    prepare(
                        archive_request(),
                        Path(temporary) / "source",
                        Mock(return_value=repository),
                        run,
                    )
                run.assert_not_called()

    def test_wrong_checkout_revision_and_process_failure_remain_failures(self):
        for failure in (
            subprocess.CompletedProcess([], 0, stdout="b" * 40),
            subprocess.CalledProcessError(47, ["git", "clone"]),
        ):
            with (
                self.subTest(failure=failure),
                tempfile.TemporaryDirectory() as temporary,
            ):
                fetch = Mock(
                    side_effect=[
                        {"private": False, "full_name": "fixture/Stuff"},
                        pull_request(),
                    ]
                )
                run = (
                    Mock(side_effect=failure)
                    if isinstance(failure, Exception)
                    else Mock(return_value=failure)
                )
                with self.assertRaises((ValueError, subprocess.CalledProcessError)):
                    prepare(archive_request(), Path(temporary) / "source", fetch, run)

    def test_archive_must_match_every_requested_identity_field(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "Where.ipa"
            write_archive(path)
            archive_request().validate_ipa(path)
            for key in (
                "InstallerAppID",
                "InstallerGitSHA",
                "InstallerRepositoryURL",
                "InstallerChannel",
                "InstallerRun",
                "InstallerAttempt",
                "InstallerFeedURL",
            ):
                with self.subTest(key=key):
                    write_archive(path, {key: "wrong"})
                    with self.assertRaisesRegex(ValueError, key):
                        archive_request().validate_ipa(path)

    def test_command_reports_missing_parameters_without_starting_processes(self):
        with (
            patch.dict("os.environ", {}, clear=True),
            redirect_stderr(io.StringIO()) as stderr,
            patch(
                "Tools.InstallerKit.Distribution.Sources.circleci_archive.prepare"
            ) as run,
        ):
            self.assertEqual(main(["prepare", "/unused"]), 1)
            self.assertIn("INSTALLER_REPOSITORY", stderr.getvalue())
            run.assert_not_called()

    def test_only_a_signed_development_host_can_stage_where(self):
        key = "com.apple.developer.icloud-container-environment"
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            (output / "export").mkdir()
            source = output / "export/Where.ipa"
            write_archive(source, {"CFBundleExecutable": "Where"})
            with zipfile.ZipFile(source, "a") as archive:
                archive.writestr("Payload/Where.app/Where", b"host executable")

            def inspect(command, *, capture_output):
                self.assertTrue(capture_output)
                self.assertEqual(command[0], "/usr/bin/codesign")
                self.assertIn("--entitlements", command)
                self.assertEqual(Path(command[-1]).read_bytes(), b"host executable")
                return subprocess.CompletedProcess(
                    command, status, data, b"sensitive details"
                )

            with patch(
                "Tools.InstallerKit.Signing.Sources.signing_profiles.subprocess.run",
                inspect,
            ):
                for status, data in (
                    (0, plistlib.dumps({key: "Production"})),
                    (0, plistlib.dumps({})),
                    (0, b""),
                    (1, plistlib.dumps({key: "Development"})),
                ):
                    with self.subTest(status=status, data=data):
                        with self.assertRaises(ValueError) as failure:
                            stage(archive_request(), output)
                        self.assertNotIn("sensitive details", str(failure.exception))
                        self.assertFalse((output / "app.ipa").exists())

                status, data = 0, plistlib.dumps({key: "Development"})
                stage(archive_request(), output)
                self.assertEqual((output / "app.ipa").read_bytes(), source.read_bytes())

    def test_staging_cannot_inspect_a_different_binary_than_the_host(self):
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            (output / "export").mkdir()
            source = output / "export/Where.ipa"
            write_archive(source, {"CFBundleExecutable": "Different"})
            with zipfile.ZipFile(source, "a") as archive:
                archive.writestr("Payload/Where.app/Where", b"unrelated executable")
            with self.assertRaisesRegex(ValueError, "Unexpected host executable"):
                stage(archive_request(), output)
            self.assertFalse((output / "app.ipa").exists())

    def test_another_app_is_propagated_and_wrong_app_archive_is_rejected(self):
        request = replace(archive_request(), app_id="throw")
        self.assertEqual(request.parameters["installer_app"], "throw")
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            (output / "export").mkdir()
            source = output / "export/Throw.ipa"
            write_archive(source)
            with self.assertRaises((KeyError, ValueError)):
                stage(request, output)
            self.assertFalse((output / "app.ipa").exists())

    def test_selected_product_is_validated_before_staging_and_never_overwritten(self):
        request = replace(archive_request(), app_id="throw")
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            (output / "export").mkdir()
            source = output / "export/Throw.ipa"
            info = {
                "CFBundleIdentifier": "com.stuff.throw",
                "InstallerAppID": "throw",
                "InstallerGitSHA": request.sha,
                "InstallerGitStatus": "clean",
                "InstallerRepositoryURL": f"https://github.com/{request.repository}",
                "InstallerChannel": request.channel,
                "InstallerRun": request.run,
                "InstallerAttempt": request.attempt,
                "InstallerFeedURL": request.feed_url,
            }
            with zipfile.ZipFile(source, "w") as archive:
                archive.writestr("Payload/Throw.app/Info.plist", plistlib.dumps(info))
                for name in (
                    "embedded.mobileprovision",
                    "_CodeSignature/CodeResources",
                ):
                    archive.writestr(f"Payload/Throw.app/{name}", b"signed fixture")
            environment = dict(
                zip(
                    (
                        "INSTALLER_REPOSITORY",
                        "INSTALLER_APP_ID",
                        "INSTALLER_BUILD_SHA",
                        "INSTALLER_CHANNEL",
                        "INSTALLER_RUN",
                        "INSTALLER_ATTEMPT",
                        "INSTALLER_FEED_URL",
                    ),
                    (
                        request.repository,
                        request.app_id,
                        request.sha,
                        request.channel,
                        request.run,
                        request.attempt,
                        request.feed_url,
                    ),
                )
            )
            with (
                patch.dict("os.environ", environment, clear=True),
                redirect_stderr(io.StringIO()) as stderr,
            ):
                self.assertEqual(main(["stage", str(output)]), 0, stderr.getvalue())
                self.assertEqual(stderr.getvalue(), "")
            self.assertEqual((output / "app.ipa").read_bytes(), source.read_bytes())
            with self.assertRaises(FileExistsError):
                stage(request, output)
