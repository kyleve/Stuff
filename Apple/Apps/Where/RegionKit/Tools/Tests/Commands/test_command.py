"""Exercise the installed launcher with local conversion data and real staging."""

from pathlib import Path
import shutil

from Apple.Apps.Where.RegionKit.Tools import release_format as fmt
from Apple.Apps.Where.RegionKit.Tools.Tests.Support import fixtures


_REFRESH = (
    "north-america",
    "refresh",
    "--us-year",
    "2026",
    "--us-display-year",
    "2025",
    "--ca-year",
    "2026",
)

# These two checkout-local replacements stop at the publisher boundary. The
# commands still have to choose the right adapter, build and publish the files.
_NORTH = """
import json
from pathlib import Path
import shutil

def refresh(cache, stage, *years):
    assert years == (2026, 2025, 2026)
    Path("refresh").write_text(str(cache))
    shutil.copytree("converted",stage,dirs_exist_ok=True)
    if Path("interrupt").exists():
        raise OSError("failed conversion")

def replay(cache, stage, lock):
    assert lock == json.loads(Path("converted/sources.lock.json").read_bytes())
    Path("replay").write_text(str(cache))
    shutil.copytree("converted",stage,dirs_exist_ok=True)
"""

_EUROPE = """
from pathlib import Path

def prepare(source,cache,stage,*,fetch):
    if fetch:
        Path("fetch").write_text(str(cache))
    (stage/"result").write_text(str(cache))
    if Path("race").exists():
        Path("occupied").mkdir()
"""


class CommandTests(fixtures.Checkout):
    def install_converter(self, name, source):
        directory = self.tools / "gis"
        directory.mkdir()
        (directory / name).write_text(source)

    def test_help_and_usage_errors_need_no_converters_and_write_nothing(self):
        before = fmt.digest(self.root)
        self.assertIn("usage: regions", self.invoke().stdout)
        self.invoke("--help")
        for args in (
            ("--check",),
            ("generate", "check"),
            ("north-america", "replay"),
            (*_REFRESH[:-2], "--output", "unused"),
            (*_REFRESH[:-1], "1999", "--output", "unused"),
            (*_REFRESH, "--us-year", "2027", "--output", "unused"),
            ("europe", "fetch", "--output", "first", "--output", "unused"),
            ("europe", "fetch"),
        ):
            with self.subTest(args=args):
                self.assertEqual(
                    self.invoke(*args, error="usage: regions").returncode, 2
                )
        self.assertEqual(fmt.digest(self.root), before)
        self.assertFalse((self.work / "unused").exists())

    def test_prepare_rereview_and_adopt(self):
        self.install_release()
        self.install_converter("north_america.py", _NORTH)
        converted = self.work / "converted"
        fixtures.north_america(converted)
        self.invoke("generate")
        # Simulate a publisher replacing bytes at an existing URL.
        lock = fmt.read_json(self.release / fmt.LOCK)
        lock["inputs"][0]["sha256"] = "0" * 64
        fixtures.write_json(self.release / fmt.LOCK, lock)
        original = fmt.digest(self.root)
        fresh = self.work / "fresh"
        result = self.invoke(*_REFRESH, "--output", "fresh")
        self.assertIn("Changed publisher bytes", result.stderr)
        self.assertEqual(
            Path((self.work / "refresh").read_text()),
            self.work / ".cache/regionkit-boundaries",
        )
        replay = (
            "north-america",
            "replay",
            "fresh/sources.lock.json",
            "--cache",
            "pins",
        )
        self.invoke(*replay, "--output", "again")
        self.assertEqual((self.work / "replay").read_text(), str(self.work / "pins"))
        self.assertEqual(fmt.digest(fresh), fmt.digest(self.work / "again"))
        sizes = fmt.read_json(fresh / "bundle-report.json")
        regions = fresh / "resources/Regions"
        files = list(regions.rglob("*.twkb"))
        self.assertEqual(sizes["uniqueFiles"], len(files))
        self.assertEqual(
            sizes["uniqueBytes"], sum(file.stat().st_size for file in files)
        )
        # Austria, Switzerland and Luxembourg use one file for both roles.
        self.assertEqual(sizes["logicalReferences"], len(files) + 3)
        self.assertEqual(sizes["artworkFiles"], 234)
        self.assertEqual(
            sizes["defaultTrackingBytes"],
            sum(
                (regions / code / "tracking.twkb").stat().st_size
                for code in ("us-CA", "us-NY")
            ),
        )
        self.assertEqual(
            sizes["bytesByRole"]["display"],
            sum(file.stat().st_size for file in regions.glob("*/display/full.twkb")),
        )
        (self.work / "interrupt").touch()
        self.invoke(*_REFRESH, "--output", "failed", error="failed conversion")
        self.assertFalse((self.work / "failed").exists())
        self.assertEqual(fmt.digest(self.root), original)

        fixtures.write_json(self.tools / "aliases.json", {"gb": ["Britain"]})
        self.invoke("north-america", "adopt", "fresh", error="north-america replay")
        self.assertFalse(self.journal.exists())
        self.assertEqual(fmt.read_json(self.release / fmt.LOCK), lock)
        self.invoke(*replay, "--output", "reviewed")
        self.invoke("north-america", "adopt", "reviewed")
        self.assertEqual(fmt.digest(self.release), fmt.digest(converted))
        self.invoke("check")

    def test_check_reports_drift_without_repair_and_generate_only_touches_owned_files(
        self,
    ):
        self.install_release()
        self.invoke("generate")
        file = self.resources / "Regions/us-CA/display/small.twkb"
        expected = file.read_bytes()
        other = self.resources / "Regions/us-HI/display/small.twkb"
        shutil.copyfile(other, file)
        self.assertNotEqual(file.read_bytes(), expected)
        self.invoke("check", error="differs")
        self.assertEqual(file.read_bytes(), other.read_bytes())
        stale = self.resources / "Regions/us-CA.twkb"
        stale.touch()
        self.invoke("generate")
        self.assertEqual(file.read_bytes(), expected)
        self.assertFalse(stale.exists())
        self.assertEqual(
            (self.resources / "Localizable.xcstrings").read_text(), "unrelated"
        )
        for name in ("candidate.py", "installer.py"):
            (self.tools / name).unlink()
        self.invoke("check")

    def test_europe_cache_defaults_and_publication_race(self):
        self.install_converter("europe.py", _EUROPE)
        self.invoke("europe", "replay", "--output", "review")
        self.assertEqual(
            (self.work / "review/result").read_text(),
            str(self.work / ".cache/regionkit-boundaries/europe"),
        )
        self.assertFalse((self.work / "fetch").exists())
        (self.work / "race").touch()
        self.invoke(
            "europe",
            "fetch",
            "--cache",
            "custom",
            "--output",
            "occupied",
            error="Already exists",
        )
        self.assertEqual((self.work / "fetch").read_text(), str(self.work / "custom"))
        self.assertEqual(list((self.work / "occupied").iterdir()), [])

    def test_unsafe_paths_fail_before_acquisition(self):
        self.install_converter("north_america.py", _NORTH)
        (self.work / "linked").symlink_to(self.root)
        (self.work / "dangling").symlink_to("missing")
        for cache, out, reason in (
            ("pins", "pins/child", "separate"),
            ("out/child", "out", "separate"),
            ("linked/new", "out", "outside"),
            ("pins", "dangling/sub", "dangling"),
            ("pins", "linked", "linked"),
        ):
            with self.subTest(cache=cache, out=out):
                self.invoke(*_REFRESH, "--cache", cache, "--output", out, error=reason)
                self.assertFalse((self.work / "refresh").exists())
                self.assertFalse((self.work / "missing").exists())
