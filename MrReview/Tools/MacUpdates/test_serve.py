import http.client
import os
import plistlib
import subprocess
import sys
import tempfile
import threading
import unittest
from http.server import ThreadingHTTPServer
from pathlib import Path

import serve


class DownloadTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name) / "private downloads"
        self.root.mkdir()
        self.server = ThreadingHTTPServer(("127.0.0.1", 0), serve.Downloads)
        self.server.directory = os.open(self.root, os.O_DIRECTORY | os.O_RDONLY)
        self.addCleanup(os.close, self.server.directory)
        self.addCleanup(self.server.server_close)
        thread = threading.Thread(target=self.server.serve_forever, args=(0.01,))
        thread.start()
        self.addCleanup(thread.join)
        self.addCleanup(self.server.shutdown)

    def request(self, path, method="GET", headers=None):
        connection = http.client.HTTPConnection(*self.server.server_address, timeout=3)
        try:
            connection.request(method, path, headers=headers or {})
            with connection.getresponse() as response:
                return response.status, response.headers, response.read()
        finally:
            connection.close()

    def test_feed_and_archive_with_and_without_mount(self):
        for name, data, kind in [
            ("appcast.xml", b"<rss/>", "application/xml"),
            ("MrReview-102.zip", bytes(range(256)) * 4096, "application/zip"),
        ]:
            (self.root / name).write_bytes(data)
            for prefix in ["/", "/mr-review-updates/"]:
                for method in ["HEAD", "GET"]:
                    status, headers, body = self.request(prefix + name, method)
                    self.assertEqual(status, 200)
                    self.assertEqual(headers["Content-Type"], kind)
                    self.assertEqual(headers["Content-Length"], str(len(data)))
                    self.assertEqual(headers["Cache-Control"], "no-store")
                    self.assertEqual(body, data if method == "GET" else b"")

    def test_only_exact_public_names_and_read_methods(self):
        for name in ["appcast.xml", "private.txt", "MrReview-0.zip", "MrReview-01.zip"]:
            (self.root / name).write_bytes(b"private")
        for path in [
            "/",
            "/private.txt",
            "/MrReview-0.zip",
            "/MrReview-01.zip",
            "/MrReview-9.zip",
            "/../appcast.xml",
            "/%2e%2e/appcast.xml",
            "/appcast.xml?path=private.txt",
            "//appcast.xml",
            "/mr-review-updates//appcast.xml",
            "/mr-review-updates/private.txt",
        ]:
            with self.subTest(path=path):
                self.assertEqual(self.request(path)[0], 404)
        self.assertEqual(self.request("/appcast.xml", "POST")[0], 501)
        self.assertEqual(
            self.request("/appcast.xml", headers={"Tailscale-Funnel-Request": "1"})[0],
            404,
        )

    def test_refuses_links_and_special_files_then_reads_replacement(self):
        secret = self.root.parent / "secret"
        secret.write_bytes(b"private")
        feed = self.root / "appcast.xml"
        feed.symlink_to(secret)
        (self.root / "MrReview-1.zip").mkdir()
        os.mkfifo(self.root / "MrReview-2.zip")
        for path in ["/appcast.xml", "/MrReview-1.zip", "/MrReview-2.zip"]:
            self.assertEqual(self.request(path)[0], 404)
        replacement = self.root / "next"
        replacement.write_bytes(b"published")
        replacement.replace(feed)
        self.assertEqual(self.request("/appcast.xml")[2], b"published")
        replacement.write_bytes(b"new")
        replacement.replace(feed)
        self.assertEqual(self.request("/appcast.xml")[2], b"new")

    def test_login_job_keeps_absolute_paths_and_port_without_shell(self):
        script = Path(serve.__file__).resolve()
        data = subprocess.check_output(
            [sys.executable, script, self.root, "--port", "8792", "--launch-agent"]
        )
        job = plistlib.loads(data)
        self.assertEqual(job["Label"], "com.stuff.mrreview.updates")
        self.assertTrue(job["KeepAlive"])
        self.assertEqual(
            job["ProgramArguments"],
            [
                sys.executable,
                "-I",
                str(script),
                str(self.root.resolve()),
                "--port",
                "8792",
            ],
        )
