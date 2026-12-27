"""Exercise the real conversion commands with local publishers only."""

import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

from Apple.Apps.Where.RegionKit.Tools.gis import north_america as boundaries
from Apple.Apps.Where.RegionKit.Tools.gis.source_cache import Replay, digest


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

    def command(self, script, *args):
        return subprocess.run(
            [
                sys.executable,
                "-B",
                self.tools / script,
                *args,
                "--cache",
                self.cache,
                "--output",
                self.out,
            ],
            cwd=self.root,
            env=dict(
                os.environ,
                PATH=str(self.root),
                CALLS=str(self.record),
                PYTHONPATH=str(self.root),
            ),
            capture_output=True,
            text=True,
        )

    def test_malformed_replay_never_downloads_even_with_matching_toolchain(self):
        lock = json.loads((self.tools / "source/release/sources.lock.json").read_text())
        lock.update(toolchain=boundaries.toolchain(), inputs=None)
        path = self.root / "request.lock"
        path.write_text(json.dumps(lock))
        replay = self.command("convert_boundaries.py", "--replay", path)
        self.assertNotEqual(0, replay.returncode)
        self.assertFalse(self.record.exists(), "replay called curl")
        self.assertIn("input", replay.stderr)
        self.assertFalse(self.cache.exists())
        self.assertFalse(self.out.exists())

        refresh = self.command(
            "convert_boundaries.py",
            "--refresh",
            "--us-year",
            "2026",
            "--us-display-year",
            "2025",
            "--ca-year",
            "2026",
        )
        self.assertNotEqual(0, refresh.returncode)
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

    def test_europe_rejects_occupied_destination_before_acquisition(self):
        self.out.mkdir()
        # Fail locally if the adapter ever tries to acquire data during this check.
        (self.root / "pyarrow.py").write_text(
            'raise AssertionError("unexpected fetch")'
        )
        fetch = self.command("europe.py", "--fetch")
        self.assertNotEqual(0, fetch.returncode)
        self.assertIn("new output directory", fetch.stderr)
        self.assertFalse(self.cache.exists())
