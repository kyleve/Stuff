"""Exercise the exported catalog, drawings and TWKB without GIS or Swift."""

import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Apple.Apps.Where.RegionKit.Tools import bundle, tiny_wkb
from Apple.Apps.Where.RegionKit.Tools.Tests.Commands import fixtures


class CatalogTests(unittest.TestCase):
    def test_hierarchy_and_search_do_not_depend_on_feature_order(self):
        country = dict(
            id="united-states", name="United States", kind="country", isLoggable=False
        )
        state = dict(
            id="us-CA",
            name="California",
            kind="state",
            parentID=country["id"],
            isLoggable=True,
            geometry=dict(display={}, tracking={}),
        )
        features = [state, country]
        result = bundle.catalog(features, {"us-CA": ["Golden State"]})
        self.assertEqual(
            result[0],
            dict(state, localizationKey="region.california", aliases=["Golden State"]),
        )
        self.assertEqual(result[1], country)
        for invalid in (
            [state],
            [country, country],
            [dict(country, id="other")],
            [dict(country, id="../us")],
            [state, dict(country, parentID="us-CA")],
            [dict(country, geometry=state["geometry"])],
            [dict(country, isLoggable=0)],
            [dict(country, isLoggable=True)],
            [country, dict(state, geometry={"tracking": {}})],
        ):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                bundle.catalog(invalid, {})
        for aliases in (
            {"typo": ["Alias"]},
            {"us-CA": "Alias"},
            {"us-CA": [" "]},
            {"us-CA": [42]},
        ):
            with self.subTest(aliases=aliases), self.assertRaises(ValueError):
                bundle.catalog(features, aliases)


class TinyWKBTests(unittest.TestCase):
    def test_delta_state_continues_across_polygons(self):
        polygons = [
            [[(0, 0), (2e-7, 0), (0, 2e-7), (0, 0)]],
            [[(-3e-7, 0), (-2e-7, 0), (-3e-7, 1e-7), (-3e-7, 0)]],
        ]
        data = bytes([0xE6, 0, 2, 1, 3, 0, 0, 4, 0, 3, 4, 1, 3, 5, 3, 2, 0, 1, 2])
        self.assertEqual(
            tiny_wkb.encode(dict(type="MultiPolygon", coordinates=polygons)), data
        )
        self.assertEqual(tiny_wkb.decode(data), polygons)

    def test_refuses_to_round_clip_or_close_bad_rings(self):
        for point in ([2.4e-7, 0], [181, 0], [0, -91], [True, 0], [float("nan"), 0]):
            with self.subTest(point=point), self.assertRaises(ValueError):
                tiny_wkb.encode(
                    dict(type="Polygon", coordinates=[[[0, 0], point, [0, 1], [0, 0]]])
                )
        with self.assertRaises(ValueError):
            tiny_wkb.encode(
                dict(type="Polygon", coordinates=[[[0, 0], [0, 1], [1, 1], [1, 0]]])
            )

    def test_rejects_bytes_the_swift_reader_cannot_load(self):
        data = tiny_wkb.encode(fixtures.TRIANGLE)
        # A six-byte encoding of polygon count 1 used to pass the Python reader.
        oversized = data[:2] + b"\x81\x80\x80\x80\x80\x00" + data[3:]
        for invalid in (
            data[1:],
            data[:2] + b"\x00",
            oversized,
            data[:-1],
            data + b"\x00",
        ):
            with self.subTest(data=invalid), self.assertRaises(ValueError):
                tiny_wkb.decode(invalid)


class BundleTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.root = Path(temporary.name)
        self.release = self.root / "Tools/source/release"
        fixtures.north_america(self.release)
        fixtures.europe(self.root / "Tools")

    def test_build_uses_tracking_names_and_keeps_full_and_reduced_views_separate(self):
        out = self.root / "new"
        bundle.build(self.root, self.release, out)
        nodes = json.loads((out / "regions.json").read_bytes())
        by_id = {node["id"]: node for node in nodes}
        self.assertEqual(
            list(by_id)[-12:], "at be fr de ie it lu nl pt es ch gb".split()
        )
        self.assertEqual(by_id["us-CA"]["name"], "tracking us-CA")
        self.assertEqual(by_id["gb"]["aliases"], ["UK"])
        self.assertFalse((out / "Regions/canada").exists())
        self.assertEqual(
            list((out / "Regions/at").iterdir()), [out / "Regions/at/display"]
        )
        self.assertEqual(
            by_id["us-CA"]["geometry"]["tracking"]["file"], "us-CA/tracking.twkb"
        )
        for code, inset, complete in (
            ("us-HI", "small-main-islands", "small"),
            ("pt", "medium", "medium-wide"),
            ("es", "small", "medium-wide"),
        ):
            with self.subTest(code=code):
                directory = out / "Regions" / code / "display"
                self.assertEqual(
                    len(tiny_wkb.decode((directory / f"{inset}.twkb").read_bytes())), 1
                )
                self.assertEqual(
                    len(tiny_wkb.decode((directory / f"{complete}.twkb").read_bytes())),
                    2,
                )
                frames = {
                    size: frame["projection"]
                    for frame in by_id[code]["artwork"]
                    for size in frame["sizes"]
                }
                self.assertEqual(frames[inset]["width"], 2)
                self.assertEqual(frames[complete]["width"], 172)

    def test_rejects_incomplete_or_unreadable_staged_outputs(self):
        write = Path.write_bytes

        def damage(path, data):
            if path.name != "regions.json":
                return write(path, data)
            nodes = json.loads(data)
            frames = next(node for node in nodes if node["id"] == "pt")["artwork"]
            wide = next(frame for frame in frames if "medium-wide" in frame["sizes"])
            file = path.parent / "Regions/pt/display/medium-wide.twkb"
            if fault == "missing":
                file.unlink()
                frames.remove(wide)
            elif fault == "duplicate":
                wide["sizes"].append("medium")
            elif fault == "projection":
                wide["projection"]["width"] = False
            elif fault == "truncated":
                write(file, file.read_bytes()[:-1])
            elif fault == "extra":
                write(file.with_name("extra.twkb"), b"")
            else:
                raise OSError("out of space")
            return write(
                path, (json.dumps(nodes, indent=2, ensure_ascii=False) + "\n").encode()
            )

        cases = {
            "missing": "Missing artwork",
            "duplicate": "duplicate artwork",
            "projection": "Invalid artwork projection",
            "truncated": "TWKB",
            "extra": "geometry files",
            "write": "out of space",
        }
        with patch.object(Path, "write_bytes", damage):
            for fault, reason in cases.items():
                with (
                    self.subTest(fault=fault),
                    self.assertRaisesRegex(
                        OSError if fault == "write" else ValueError, reason
                    ),
                ):
                    bundle.build(self.root, self.release, self.root / fault)

    def test_missing_inputs_fail_before_staging(self):
        output = self.root / "output"
        (self.release / "north-america.geojson.gz").unlink()
        with self.assertRaisesRegex(ValueError, "north-america.geojson.gz"):
            bundle.build(self.root, self.release, output)
        self.assertFalse(output.exists())
