from contextlib import redirect_stderr, redirect_stdout
from dataclasses import replace
from functools import partial
import io
from pathlib import Path
import plistlib
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch
import zipfile

from Tools.InstallerKit.circleci_archive import main, prepare, stage
from Tools.InstallerKit.Tests.Support.archive import (
    archive_request,
    invalid_archives,
    mismatched_product,
    pull_request,
    where_only_controller,
    write_archive,
)
from Tools.repository import repository_root


def archive_environment(request):
    return {
        "INSTALLER_REPOSITORY": request.repository,
        "INSTALLER_APP_ID": request.app_id,
        "INSTALLER_BUILD_SHA": request.sha,
        "INSTALLER_CHANNEL": request.channel,
        "INSTALLER_RUN": request.run,
        "INSTALLER_ATTEMPT": request.attempt,
        "INSTALLER_FEED_URL": request.feed_url,
    }


class CircleCIArchiveTests(unittest.TestCase):
    def prepare_pr(self, request, source, pr, run):
        responses = [{"private": False, "full_name": request.repository}, pr]
        with (
            patch.dict(
                "os.environ",
                {**archive_environment(request), "GH_TOKEN": "must-not-send"},
                clear=True,
            ),
            patch(
                "Tools.InstallerKit.github_api.request_json",
                side_effect=responses,
            ) as github,
            patch(
                "Tools.InstallerKit.circleci_archive.prepare", partial(prepare, run=run)
            ),
            redirect_stderr(io.StringIO()) as stderr,
        ):
            code = main(["prepare", str(source)])
        self.assertEqual(
            [call.args[0].full_url for call in github.call_args_list],
            [
                "https://api.github.com/repos/fixture/Stuff",
                "https://api.github.com/repos/fixture/Stuff/pulls/42",
            ],
        )
        for call in github.call_args_list:
            self.assertIsNone(call.args[0].get_header("Authorization"))
        return code, stderr.getvalue()

    def test_invalid_request_values_fail_before_processes(self):
        with (
            tempfile.TemporaryDirectory() as temporary,
            where_only_controller(Path(temporary)),
        ):
            request = archive_request()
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
                    replace(request, **change)

    def test_wrong_signing_product_stops_before_checkout(self):
        env = archive_environment(archive_request())
        with (
            tempfile.TemporaryDirectory() as temporary,
            mismatched_product(Path(temporary)),
            patch.dict("os.environ", env, clear=True),
            patch("Tools.InstallerKit.circleci_archive.prepare") as checkout,
            redirect_stderr(io.StringIO()) as stderr,
        ):
            self.assertEqual(main(["prepare", temporary]), 1)
            self.assertIn("Signing product does not match", stderr.getvalue())
            checkout.assert_not_called()

    def test_checkout_uses_the_exact_current_commit_and_separate_arguments(self):
        request = archive_request()
        run = Mock(
            return_value=subprocess.CompletedProcess([], 0, stdout=request.sha + "\n")
        )
        with tempfile.TemporaryDirectory(prefix="archive ü ") as temporary:
            source = Path(temporary) / "source with spaces"

            def create_source(args, **_):
                if "checkout" in args:
                    source.mkdir()
                    (source / "xcode").touch(mode=0o755)
                return run.return_value

            run.side_effect = create_source
            code, error = self.prepare_pr(request, source, pull_request(), run)
            self.assertEqual(code, 0, error)
            commands = [call.args[0] for call in run.call_args_list]
            self.assertEqual(
                commands[0][-2:], ["https://github.com/fixture/Stuff.git", str(source)]
            )
            self.assertEqual(commands[1][-2:], ["origin", request.sha])
            self.assertEqual(commands[2][-3:], ["checkout", "--detach", request.sha])
            self.assertIn("core.hooksPath=/dev/null", commands[2])

    def test_archive_rejects_incompatible_source_during_checkout(self):
        request = archive_request()
        for launcher in ("ide", "xcode"):
            with self.subTest(launcher=launcher), tempfile.TemporaryDirectory() as tmp:
                source = Path(tmp) / "source"

                def run(args, **_):
                    if "checkout" in args:
                        source.mkdir()
                        (source / launcher).touch(
                            mode=0o755 if launcher == "ide" else 0o644
                        )
                    return subprocess.CompletedProcess(args, 0, stdout=request.sha)

                code, error = self.prepare_pr(request, source, pull_request(), run)
                self.assertEqual(code, 1)
                self.assertIn("executable ./xcode", error)
                self.assertIn(str(source), error)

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
                code, error = self.prepare_pr(
                    request, Path(temporary) / "source", value, run
                )
                self.assertEqual(code, 1)
                self.assertRegex(error, "no longer current|merge conflicts")
                run.assert_not_called()

    def test_prepare_command_emits_skip_marker_only_for_a_superseded_main(self):
        request = replace(archive_request(), channel="main")
        for result, expected in ((False, 0), (True, 0), (ValueError("bad ref"), 1)):
            with (
                self.subTest(result=result),
                tempfile.TemporaryDirectory() as temporary,
                patch.dict("os.environ", archive_environment(request), clear=True),
                patch(
                    "Tools.InstallerKit.circleci_archive.prepare", side_effect=[result]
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

    def test_validate_requires_the_requested_run(self):
        request = archive_request()
        command = [
            sys.executable,
            "-B",
            "-S",
            "-m",
            "Tools.InstallerKit.circleci_archive",
        ]
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "Where.ipa"
            for run, status in ((request.run, 0), ("99", 1)):
                with self.subTest(run=run):
                    write_archive(path, {"InstallerRun": run})
                    result = subprocess.run(
                        [*command, "validate", path],
                        cwd=repository_root(__file__),
                        env=archive_environment(request),
                        capture_output=True,
                        text=True,
                    )
                    self.assertEqual(result.returncode, status, result.stderr)
                    if status:
                        self.assertIn("InstallerRun", result.stderr)

    def test_stage_rejects_wrong_stamps_and_missing_extension_before_host_inspection(
        self,
    ):
        request = archive_request()
        with tempfile.TemporaryDirectory() as temporary:
            output = Path(temporary)
            (output / "export").mkdir()
            for fault in invalid_archives(output / "export/Where.ipa"):
                with self.subTest(fault=fault):
                    with self.assertRaisesRegex((ValueError, KeyError), fault):
                        stage(request, output)
                    self.assertFalse((output / "app.ipa").exists())

    def test_command_reports_missing_parameters_without_starting_processes(self):
        with (
            patch.dict("os.environ", {}, clear=True),
            redirect_stderr(io.StringIO()) as stderr,
            patch("Tools.InstallerKit.circleci_archive.prepare") as run,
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

            with patch("Tools.InstallerKit.signing_profiles.subprocess.run", inspect):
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
            environment = archive_environment(request)
            with (
                patch.dict("os.environ", environment, clear=True),
                redirect_stderr(io.StringIO()) as stderr,
            ):
                self.assertEqual(main(["stage", str(output)]), 0, stderr.getvalue())
                self.assertEqual(stderr.getvalue(), "")
            self.assertEqual((output / "app.ipa").read_bytes(), source.read_bytes())
            with self.assertRaises(FileExistsError):
                stage(request, output)
