"""Tiny boundaries with real source membership, provenance and separate European pins."""

import gzip
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from Apple.Apps.Where.RegionKit.Tools import release_format as fmt
from Apple.Apps.Where.RegionKit.Tools import tiny_wkb

TOOLS = Path(__file__).resolve().parents[2]
TRIANGLE = {"type": "Polygon", "coordinates": [[[0, 0], [2, 0], [0, 4], [0, 0]]]}
ISLANDS = {
    "type": "MultiPolygon",
    "coordinates": [
        TRIANGLE["coordinates"],
        [[[-170, 0], [-169, 0], [-170, 1], [-170, 0]]],
    ],
}


def write_json(path, data):
    path.write_text(json.dumps(data), encoding="utf-8")


def checksum(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def pin(release, lock):
    lock["report"]["sha256"] = checksum(release / fmt.REPORT)
    for role, file in fmt.NORMALIZED.items():
        lock["normalized"][role]["sha256"] = checksum(release / file)
    write_json(release / fmt.LOCK, lock)


def north_america(release):
    release.mkdir(parents=True)
    source = TOOLS / "source/release"
    report = fmt.read_json(source / fmt.REPORT)
    accuracy = report["trackingAccuracy"]
    accuracy["maximumUpperBoundMetres"] = 0
    for member in accuracy["members"].values():
        member.update(
            sha256=hashlib.sha256(tiny_wkb.encode(TRIANGLE)).hexdigest(),
            upperBoundMetres=0,
        )
    write_json(
        release / fmt.REPORT,
        {key: report[key] for key in ("trackingAccuracy", "sourceMembership")},
    )
    for role, filename in fmt.NORMALIZED.items():
        features = []
        for member in report["sourceMembership"][role]:
            code = member["catalogID"]
            if code is None:
                continue
            parent = member["countryID"]
            kind = "state" if parent == "united-states" else "province"
            if code == "us-DC":
                kind = "federalDistrict"
            if code in ("us-PR", "ca-YT", "ca-NT", "ca-NU"):
                kind = "territory"
            props = dict(
                id=code,
                name=f"{role} {code}",
                kind=kind,
                parentID=parent,
                isLoggable=True,
                source=fmt.PRODUCTS[parent][role],
            )
            geometry = ISLANDS if role == "display" and code == "us-HI" else TRIANGLE
            features.append(dict(type="Feature", properties=props, geometry=geometry))
        # A publisher can change display ordering without changing the tracking order.
        if role == "display":
            features.reverse()
        data = json.dumps(dict(type="FeatureCollection", features=features)).encode()
        (release / filename).write_bytes(gzip.compress(data, mtime=0))
    pin(release, fmt.read_json(source / fmt.LOCK))


def europe(tools):
    source = tools / "source/europe"
    source.mkdir(parents=True)
    write_json(tools / "aliases.json", {"gb": ["UK"]})
    write_json(tools / "europe.json", {})
    (source / "countries.geojson.gz").write_bytes(gzip.compress(b"{}", mtime=0))
    lock = fmt.read_json(TOOLS / "source/europe" / fmt.LOCK)
    lock.update(
        inputs=checksum(tools / "europe.json"),
        geojson=checksum(source / "countries.geojson.gz"),
    )
    for code, member in lock["countries"].items():
        for role, area in member["geometry"].items():
            geometry = ISLANDS if code in ("pt", "es") else TRIANGLE
            file = source / area["file"]
            file.write_bytes(tiny_wkb.encode(geometry))
            area["sha256"] = checksum(file)
            if role == "tracking":
                member["trackingAccuracy"]["sha256"] = area["sha256"]
    write_json(source / fmt.LOCK, lock)
    (tools / "europe.sha256").write_text(checksum(source / fmt.LOCK) + "\n")


class BundleInputs(unittest.TestCase):
    """A complete miniature release with no launcher or installed resources."""

    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.tools = self.root / "Tools"
        self.release = self.tools / "source/release"
        north_america(self.release)
        europe(self.tools)


class Checkout(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory(prefix="RegionKit Côte ")
        self.addCleanup(directory.cleanup)
        self.work = Path(directory.name).resolve()
        (self.work / ".git").touch()
        self.root = self.work / "Apple/Apps/Where/RegionKit"
        self.tools = self.root / "Tools"
        self.resources = self.root / "Sources/Resources"
        self.resources.mkdir(parents=True)
        (self.resources / "Localizable.xcstrings").write_text("unrelated")
        for package in (TOOLS, TOOLS / "bundle"):
            destination = self.tools / package.relative_to(TOOLS)
            destination.mkdir()
            for module in package.glob("*.py"):
                shutil.copy2(module, destination)
        self.launcher = self.root / "regions"
        shutil.copy2(TOOLS.parent / "regions", self.launcher)
        self.release = self.tools / "source/release"
        self.journal = self.root / fmt.JOURNAL
        self.env = dict(
            os.environ, PATH=str(Path(sys.executable).parent), HOME=str(self.work)
        )

    def install_release(self):
        europe(self.tools)
        north_america(self.release)

    def invoke(self, *args, error=None):
        result = subprocess.run(
            [self.launcher, *args],
            cwd=self.work,
            env=self.env,
            text=True,
            capture_output=True,
        )
        if error is None:
            self.assertEqual(result.returncode, 0, result.stderr)
        else:
            self.assertNotEqual(result.returncode, 0, args)
            self.assertIn(error, result.stderr)
            self.assertNotIn("Traceback", result.stderr)
        return result
