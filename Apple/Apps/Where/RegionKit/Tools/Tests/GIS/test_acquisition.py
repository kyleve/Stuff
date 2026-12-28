"""Exercise the real conversion commands with local publishers only."""

from contextlib import redirect_stderr
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

from Apple.Apps.Where.RegionKit.Tools import command

from Apple.Apps.Where.RegionKit.Tools.gis import north_america as boundaries
from Apple.Apps.Where.RegionKit.Tools.gis.source_cache import Downloads, Replay, digest


class AcquisitionTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        self.cache = self.root / "cache"
        self.out = self.root / "out"
        self.tools = Path(boundaries.__file__).parent.parent
        self.record = self.root / "called"
        curl = self.root / "curl"
        curl.write_text('#!/bin/sh\necho "$@" >> "$CALLS"\nexit 23\n')
        curl.chmod(0o700)

    def command(self, *args):
        return subprocess.run(
            [
                self.tools.parent / "regions",
                *args,
                "--cache",
                self.cache,
                "--output",
                self.out,
            ],
            cwd=self.root,
            env=dict(
                os.environ,
                PATH=os.pathsep.join(
                    [str(Path(sys.executable).parent), str(self.root)]
                ),
                CALLS=str(self.record),
                PYTHONPATH=os.pathsep.join(
                    [str(Path(sys.executable).parent), str(self.root)]
                ),
            ),
            capture_output=True,
            text=True,
        )

    def test_malformed_replay_never_downloads_even_with_matching_toolchain(self):
        lock = json.loads((self.tools / "source/release/sources.lock.json").read_text())
        lock.update(toolchain=boundaries.toolchain(), inputs=None)
        path = self.root / "request.lock"
        path.write_text(json.dumps(lock))
        replay = self.command("north-america", "replay", path)
        self.assertNotEqual(0, replay.returncode)
        self.assertFalse(self.record.exists(), "replay called curl")
        self.assertIn("input", replay.stderr)
        self.assertFalse(self.cache.exists())
        self.assertFalse(self.out.exists())

        refresh = self.command(
            "north-america",
            "refresh",
            "--us-year",
            "2026",
            "--us-display-year",
            "2025",
            "--ca-year",
            "2026",
        )
        self.assertEqual(23, refresh.returncode, refresh.stderr)
        self.assertIn("https://", self.record.read_text())

    def test_replay_requires_distinct_pins_and_regular_files_for_the_original_url(self):
        source = self.root / "payload"
        source.write_bytes(b"1")
        checksum = digest(source)
        pin = dict(key="row", url="https://example.org/data", bytes=1, sha256=checksum)
        for pins in ([], [pin, pin], [dict(pin, bytes=True)]):
            with self.subTest(pins=pins), self.assertRaises(ValueError):
                Replay(self.cache, pins)
        reader = Replay(self.cache, [pin])
        with self.assertRaisesRegex(ValueError, "Missing"):
            reader.get("row", pin["url"])
        self.assertFalse(self.cache.exists())
        self.cache.mkdir()
        (self.cache / checksum).symlink_to(source)
        with self.assertRaisesRegex(ValueError, "cached input"):
            reader.get("row", pin["url"])
        with self.assertRaisesRegex(ValueError, "unexpected source pin"):
            reader.get("row", "https://example.org/other")

    def test_an_empty_response_cannot_enter_the_cache_or_the_lock(self):
        downloads = Downloads(self.cache)
        with patch("subprocess.run"), self.assertRaisesRegex(ValueError, "Empty"):
            downloads.get("row", "https://example.org/data")
        self.assertEqual(list(self.cache.iterdir()), [])
        self.assertEqual(downloads.inputs, [])

    def test_replay_has_to_reproduce_the_whole_lock_including_every_input(self):
        def fetch(args, *, check):
            Path(args[args.index("--output") + 1]).write_bytes(b"data")

        url = "https://example.org/data"
        downloads = Downloads(self.cache)
        with patch("subprocess.run", side_effect=fetch):
            downloads.get("row", url)
        (pin,) = downloads.inputs
        lock = dict(
            version=4,
            toolchain=boundaries.toolchain(),
            usYear=2026,
            usDisplayYear=2025,
            caYear=2026,
            inputs=[pin],
        )

        def convert(reader, output, *years):
            self.assertEqual(reader.get("row", url).read_bytes(), b"data")
            return dict(lock, inputs=reader.inputs)

        with patch.object(boundaries, "build_release", convert):
            boundaries.replay(self.cache, self.out, lock)
            for changed in (
                dict(lock, inputs=[pin, dict(pin, key="unused")]),
                dict(lock, report={"sha256": "0" * 64}),
            ):
                with self.assertRaisesRegex(ValueError, "diverged"):
                    boundaries.replay(self.cache, self.out, changed)

    def test_only_explicit_european_fetch_reads_the_publisher(self):
        arrow = Mock()
        publisher = arrow.parquet.ParquetFile
        publisher.side_effect = OSError("publisher offline")
        stderr = io.StringIO()

        def invoke(action):
            return command.main(
                [
                    "europe",
                    action,
                    "--cache",
                    str(self.cache),
                    "--output",
                    str(self.out),
                ]
            )

        # Replace the first external read. Never contact S3, even if validation regresses.
        modules = {
            "pyarrow": arrow,
            "pyarrow.fs": arrow.fs,
            "pyarrow.parquet": arrow.parquet,
        }
        with patch.dict(sys.modules, modules), redirect_stderr(stderr):
            self.out.mkdir()
            self.assertNotEqual(0, invoke("fetch"))
            self.assertIn("new output directory", stderr.getvalue())
            self.out.rmdir()
            self.assertNotEqual(0, invoke("replay"))
            self.assertIn("cached input", stderr.getvalue())
            self.assertFalse(self.cache.exists())
            publisher.assert_not_called()
            self.assertNotEqual(0, invoke("fetch"))
            self.assertIn("publisher offline", stderr.getvalue())
            publisher.assert_called_once()
            self.assertFalse(self.out.exists())
