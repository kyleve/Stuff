"""Policy regressions for prototype ownership, lifecycle, and current URLs."""

import contextlib
import io
import json
import os
from pathlib import Path
import socket
import subprocess
import tempfile
import unittest
from unittest.mock import patch

from Tools.Web import astro_project


class PrototypeTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory(prefix="prototype ü ")
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name).resolve()
        (self.root / ".git").mkdir()
        self.project = self.root / "A prototype"
        self.project.mkdir()
        (self.project / "astro.config.mjs").touch()
        (self.project / ".astro").mkdir()
        self.record = {
            "pid": 123456,
            "port": 4321,
            "url": "http://localhost:4321/",
            "background": True,
            "startedAt": "2026-11-15T12:00:00Z",
            "urls": {"network": ["http://192.0.2.1:4321/"]},
        }
        self.path = self.project / ".astro/dev.json"
        self.write_record()
        self.server = astro_project.read_server(self.project)

    def write_record(self):
        self.path.write_text(json.dumps(self.record))

    def test_explicit_path_handles_astro_metadata_that_omits_base(self):
        self.record["url"] = "http://localhost:4321"
        self.record["urls"]["local"] = ["http://localhost:4321/"]
        self.write_record()
        server = astro_project.read_server(self.project)
        with (
            patch.object(
                astro_project,
                "current_network",
                return_value={"addresses": [("en0", "192.0.2.2")], "tailnet": None},
            ),
            patch.object(astro_project, "responds", return_value=True) as responds,
            contextlib.redirect_stdout(io.StringIO()) as output,
        ):
            astro_project.report(self.project, server, path="/demo/")
        self.assertIn("http://localhost:4321/demo/", output.getvalue())
        self.assertIn("http://192.0.2.2:4321/demo/", output.getvalue())
        self.assertTrue(
            all(call.args[1].path == "/demo/" for call in responds.call_args_list)
        )

    def test_missing_and_dead_records_do_not_mutate_status(self):
        before = self.path.read_bytes()
        with patch.object(os, "kill", side_effect=ProcessLookupError):
            self.assertIsNone(astro_project.live_server(self.project))
        self.assertEqual(self.path.read_bytes(), before)
        self.path.unlink()
        self.assertIsNone(astro_project.read_server(self.project))

    def test_uninspectable_process_is_not_absent(self):
        before = self.path.read_bytes()
        with patch.object(os, "kill", side_effect=PermissionError("denied")):
            with self.assertRaisesRegex(PermissionError, "denied"):
                astro_project.live_server(self.project)
        self.assertEqual(self.path.read_bytes(), before)

    def test_exit_during_inspection_is_absence_but_other_errors_propagate(self):
        for later, expected in ((ProcessLookupError(), False), (None, None)):
            with (
                patch.object(os, "kill", side_effect=[None, later]),
                patch.object(
                    astro_project,
                    "process_identity",
                    side_effect=FileNotFoundError("gone"),
                ),
            ):
                if expected is False:
                    self.assertFalse(
                        astro_project.owns_process(self.project, self.server)
                    )
                else:
                    with self.assertRaisesRegex(FileNotFoundError, "gone"):
                        astro_project.owns_process(self.project, self.server)

    def test_invalid_records_fail_without_removal(self):
        for bad in (
            [],
            {**self.record, "pid": True},
            {**self.record, "port": 0},
            {**self.record, "url": {}},
            {**self.record, "url": "http://example.com:4321/"},
        ):
            with self.subTest(record=bad):
                self.path.write_text(json.dumps(bad))
                with self.assertRaises(ValueError):
                    astro_project.read_server(self.project)
                self.assertEqual(json.loads(self.path.read_text()), bad)
        self.path.write_text("not json")
        with self.assertRaises(ValueError):
            astro_project.read_server(self.project)
        self.assertEqual(self.path.read_text(), "not json")

    def identity(self, platform, project=None):
        project = project or self.project
        argv = [
            "/tool chain/node",
            str(self.root / "node_modules/astro/bin/astro.mjs"),
            "dev",
            "--port",
            "4321",
            "--host",
            "0.0.0.0",
            "--config",
            "astro.config.mjs",
            "--root",
            str(project),
            "--json",
        ]
        identity = argv if platform == "linux" else (argv[0], " ".join(argv[1:]))
        return identity, project

    def test_owned_absolute_root_with_spaces_and_unicode_on_both_platforms(self):
        for platform in ("darwin", "linux"):
            with (
                self.subTest(platform=platform),
                patch.object(astro_project.sys, "platform", platform),
                patch.object(os, "kill"),
                patch.object(
                    astro_project,
                    "process_identity",
                    return_value=self.identity(platform),
                ),
            ):
                self.assertTrue(astro_project.owns_process(self.project, self.server))

    def test_another_astro_project_or_mismatched_cwd_is_not_owned(self):
        other = self.root / "A prototype other"
        for platform in ("darwin", "linux"):
            for identity in (
                self.identity(platform, other),
                (self.identity(platform)[0], other),
            ):
                with (
                    self.subTest(platform=platform, identity=identity),
                    patch.object(astro_project.sys, "platform", platform),
                    patch.object(os, "kill"),
                    patch.object(
                        astro_project, "process_identity", return_value=identity
                    ),
                ):
                    with self.assertRaisesRegex(ValueError, "not an owned"):
                        astro_project.owns_process(self.project, self.server)

    def test_arbitrary_process_and_foreground_server_are_not_owned(self):
        for identity in (
            (["python3", "other.py"], self.project),
            self.identity("linux"),
        ):
            with (
                patch.object(astro_project.sys, "platform", "linux"),
                patch.object(os, "kill"),
                patch.object(astro_project, "process_identity", return_value=identity),
            ):
                server = astro_project.Server(
                    self.server.pid, 4321, "/", False, self.record
                )
                with self.assertRaisesRegex(ValueError, "not an owned"):
                    astro_project.owns_process(self.project, server)

    def test_report_uses_current_reachable_addresses_and_ignores_cached_urls(self):
        calls = []

        def responds(host, server, *, require_lan=False):
            calls.append(host)
            return host != "192.0.2.3"

        with (
            patch.object(
                astro_project,
                "current_network",
                return_value={
                    "addresses": [("en0", "192.0.2.2"), ("vpn", "192.0.2.3")],
                    "tailnet": None,
                },
            ),
            patch.object(astro_project, "responds", side_effect=responds),
            contextlib.redirect_stdout(io.StringIO()) as output,
        ):
            astro_project.report(self.project, self.server, lan_required=True)
        self.assertIn("http://192.0.2.2:4321/", output.getvalue())
        self.assertNotIn("192.0.2.1", output.getvalue())
        self.assertNotIn("http://192.0.2.3", output.getvalue())
        self.assertEqual(calls, ["127.0.0.1", "192.0.2.2", "192.0.2.3"])

    def test_lan_request_cannot_succeed_for_loopback_only_server(self):
        with (
            patch.object(
                astro_project,
                "current_network",
                return_value={"addresses": [], "tailnet": None},
            ),
            patch.object(astro_project, "responds", return_value=True),
            contextlib.redirect_stdout(io.StringIO()),
        ):
            with self.assertRaisesRegex(ValueError, "LAN preview is unavailable"):
                astro_project.report(self.project, self.server, lan_required=True)

    def test_http_failure_is_bounded_and_diagnostic(self):
        with patch.object(astro_project, "responds", return_value=False):
            with self.assertRaisesRegex(ValueError, "no successful HTTP response"):
                astro_project.report(self.project, self.server)

    def test_probes_do_not_follow_redirects_or_use_proxy_environment(self):
        with patch.object(astro_project.http.client, "HTTPConnection") as connection:
            connection.return_value.getresponse.return_value.status = 302
            self.assertFalse(astro_project.responds("192.0.2.2", self.server))
            connection.assert_called_once_with("192.0.2.2", 4321, timeout=2)
            connection.return_value.request.assert_called_once_with(
                "GET", "/", headers={"X-Stuff-Probe": "1"}
            )
            connection.return_value.close.assert_called_once()

    def test_only_the_astro_process_can_answer_a_network_probe(self):
        with patch.object(astro_project.http.client, "HTTPConnection") as connection:
            response = connection.return_value.getresponse.return_value
            response.status = 200
            for pid in (None, "654321", str(self.server.pid)):
                response.getheader.return_value = pid
                self.assertEqual(
                    astro_project.responds("100.64.0.1", self.server),
                    pid == str(self.server.pid),
                )

    def test_failed_rediscovery_cannot_relabel_a_tailnet_listener_as_lan(self):
        with (
            patch.object(
                astro_project,
                "current_network",
                return_value={"addresses": [("utun1", "100.64.0.1")], "tailnet": None},
            ),
            patch.object(astro_project.http.client, "HTTPConnection") as connection,
            contextlib.redirect_stdout(io.StringIO()) as output,
        ):
            response = connection.return_value.getresponse.return_value
            response.status = 200
            response.getheader.side_effect = {
                "X-Stuff-Preview": str(self.server.pid)
            }.get
            with self.assertRaisesRegex(ValueError, "LAN preview is unavailable"):
                astro_project.report(self.project, self.server, lan_required=True)
            self.assertNotIn("Network (", output.getvalue())

    def test_tailnet_alone_satisfies_default_but_not_explicit_lan(self):
        address = "100.64.0.1"
        network = {"addresses": [["utun1", address]], "tailnet": address, "https": None}
        with (
            patch("Tools.Web.astro_site.resolve_mise", return_value="/pinned/mise"),
            patch.object(
                astro_project.subprocess,
                "run",
                return_value=subprocess.CompletedProcess(
                    [], 0, json.dumps(network), ""
                ),
            ) as run,
            patch.object(astro_project, "responds", return_value=True),
            contextlib.redirect_stdout(io.StringIO()) as output,
        ):
            astro_project.report(self.project, self.server, path="/demo/")
            self.assertIn("Tailscale: http://100.64.0.1:4321/demo/", output.getvalue())
            self.assertNotIn("Network (", output.getvalue())
            self.assertEqual(
                run.call_args.args[0][:5],
                ["/pinned/mise", "exec", "node", "--", "node"],
            )
            self.assertEqual(run.call_args.kwargs["cwd"], astro_project.SOURCE_ROOT)
            self.assertEqual(
                run.call_args.args[0][-3:], ["4321", str(self.server.pid), "/demo/"]
            )
            with self.assertRaisesRegex(ValueError, "LAN preview is unavailable"):
                astro_project.report(self.project, self.server, lan_required=True)

    def test_verified_serve_link_replaces_the_http_tailnet_address(self):
        secure = "https://example.test.ts.net:9443/demo/"
        network = {
            "addresses": [("utun1", "100.64.0.1")],
            "tailnet": "100.64.0.1",
            "https": secure,
        }
        with (
            patch.object(astro_project, "current_network", return_value=network),
            patch.object(astro_project, "responds", return_value=True),
            contextlib.redirect_stdout(io.StringIO()) as output,
        ):
            astro_project.report(self.project, self.server, path="/demo/")
        self.assertIn("Local: http://localhost:4321/demo/", output.getvalue())
        self.assertIn(f"Tailscale: {secure}", output.getvalue())
        self.assertNotIn("100.64.", output.getvalue())
        self.assertNotIn("Network (", output.getvalue())

    def test_missing_or_unreachable_tailnet_keeps_local_url(self):
        for address in (None, "100.64.0.1"):
            with (
                self.subTest(address=address),
                patch.object(
                    astro_project,
                    "current_network",
                    return_value={"addresses": [], "tailnet": address, "https": None},
                ),
                patch.object(astro_project, "responds", side_effect=[True, False]),
                contextlib.redirect_stdout(io.StringIO()) as output,
            ):
                astro_project.report(self.project, self.server)
                self.assertIn("Local: http://localhost:4321/", output.getvalue())
                self.assertIn("unavailable", output.getvalue())
                self.assertNotIn("http://100.", output.getvalue())

    def test_repeated_start_reuses_server_without_launching(self):
        with (
            patch.object(astro_project, "astro_command"),
            patch.object(astro_project, "live_server", return_value=self.server),
            patch.object(astro_project, "run_astro") as run,
            patch.object(astro_project, "report") as report,
            contextlib.redirect_stdout(io.StringIO()),
        ):
            self.assertEqual(
                astro_project.start(self.project, None, True, path="/demo/"), 0
            )
            run.assert_not_called()
            report.assert_called_once_with(
                self.project,
                self.server,
                path="/demo/",
                lan_required=True,
                wait_seconds=10,
            )

    def test_existing_port_mismatch_preserves_server(self):
        with (
            patch.object(astro_project, "astro_command"),
            patch.object(astro_project, "live_server", return_value=self.server),
            patch.object(astro_project, "run_astro") as run,
        ):
            with self.assertRaisesRegex(ValueError, "Already running on port 4321"):
                astro_project.start(self.project, 4322, False)
            run.assert_not_called()

    def test_start_refuses_a_busy_port_before_astro(self):
        with socket.socket() as listener:
            listener.bind(("127.0.0.1", 0))
            listener.listen()
            with (
                patch.object(astro_project, "astro_command"),
                patch.object(astro_project, "live_server", return_value=None),
                patch.object(astro_project, "run_astro") as run,
            ):
                with self.assertRaisesRegex(ValueError, "Port .* is unavailable"):
                    astro_project.start(self.project, listener.getsockname()[1], False)
                run.assert_not_called()

    def test_start_passes_host_and_port_to_native_background_lifecycle(self):
        with (
            patch.object(astro_project, "astro_command"),
            patch.object(
                astro_project, "live_server", side_effect=[None, None, self.server]
            ),
            patch.object(astro_project, "run_astro", return_value=0) as run,
            patch.object(astro_project, "report"),
            patch.object(astro_project.socket, "socket"),
        ):
            self.assertEqual(astro_project.start(self.project, 4321, True), 0)
            run.assert_called_once_with(
                self.project,
                "dev",
                "--host",
                "0.0.0.0",
                "--port",
                "4321",
                "--background",
            )

    def test_competing_start_is_rejected_without_launch(self):
        with (
            astro_project.lifecycle_lock(self.project),
            patch.object(astro_project, "astro_command"),
            patch.object(astro_project, "live_server", return_value=None),
            patch.object(astro_project, "run_astro") as run,
        ):
            with self.assertRaisesRegex(ValueError, "Another Astro start/stop"):
                astro_project.start(self.project, None, False)
            run.assert_not_called()

    def test_stop_rechecks_record_before_delegating(self):
        changed = astro_project.Server(654321, 4321, "/", True, {})
        with (
            patch.object(
                astro_project, "live_server", side_effect=[self.server, changed]
            ),
            patch.object(astro_project, "astro_command"),
            patch.object(astro_project, "run_astro") as run,
        ):
            with self.assertRaisesRegex(ValueError, "Server changed"):
                astro_project.stop(self.project)
            run.assert_not_called()

    def test_stop_checks_native_result_and_process_exit(self):
        with (
            patch.object(astro_project, "live_server", return_value=self.server),
            patch.object(astro_project, "astro_command"),
            patch.object(astro_project, "run_astro", return_value=0) as run,
            patch.object(astro_project, "owns_process", return_value=False),
        ):
            self.assertEqual(astro_project.stop(self.project), 0)
            run.assert_called_once_with(self.project, "dev", "stop")

    def test_native_failure_and_signal_status_are_preserved(self):
        for code, expected in ((17, 17), (-15, 143)):
            with (
                patch.object(astro_project, "astro_command", return_value=["fake"]),
                patch.object(
                    astro_project.subprocess,
                    "run",
                    return_value=subprocess.CompletedProcess([], code),
                ),
            ):
                self.assertEqual(
                    astro_project.run_astro(self.project, "check"), expected
                )


if __name__ == "__main__":
    unittest.main()
