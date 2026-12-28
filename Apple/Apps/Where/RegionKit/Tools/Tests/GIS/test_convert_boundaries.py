"""Small offline fixtures for the GIS maintainer tool. Run with its pinned virtual environment."""

import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, patch
from zipfile import ZipFile

import pyproj
import shapefile
import shapely
from shapely.geometry import MultiPolygon, Point, Polygon, box

from Apple.Apps.Where.RegionKit.Tools.gis import north_america as boundaries


def native_polygon_fixture(length=5, extra_feature=False):
    # One tiny synthetic ArcGIS PBF. All test field lengths fit in one byte.
    def field(number, data):
        return bytes((number * 8 + 2, len(data))) + data

    geometry = field(2, bytes((length,))) + field(3, bytes(length * 2))
    feature = field(15, field(2, geometry))
    result = bytes((7 * 8, 3)) + feature * (2 if extra_feature else 1)
    return field(2, field(1, result))


class ArcGISFixture:
    def __init__(self, root, year=2021, product="statcanCartographic"):
        self.product = product
        self.root = root
        self.year = year
        self.inventory = [
            {
                "type": "Feature",
                "properties": {
                    "PRUID": uid,
                    "PRENAME": code,
                    "PRFNAME": code,
                    "DGUID": f"{year}A0002{uid}",
                },
                "geometry": None,
            }
            for uid, code in boundaries.CANADA.items()
        ]
        self.urls = {}
        self.error = None
        self.pbf = native_polygon_fixture()

    def get(self, key, url):
        self.urls[key] = url
        edition = "a" if self.product == "statcanDigital" else "b"
        layer_name = f"lpr_000{edition}{str(self.year)[-2:]}s_e"
        if key == f"{self.product}-service":
            value = {
                "layers": [{"name": layer_name, "id": 7}],
                "serviceDescription": f"{self.year}-01-01",
            }
        elif key == f"{self.product}-layer":
            value = {
                "name": layer_name,
                "geometryType": "esriGeometryPolygon",
                "sourceSpatialReference": {"wkid": 3347},
                "fields": [
                    {"name": f, "type": "esriFieldTypeString"}
                    for f in boundaries.FIELDS
                ],
            }
        elif key == f"{self.product}-inventory":
            value = {"type": "FeatureCollection", "features": self.inventory}
        elif key.endswith("-topology"):
            path = self.root / key
            path.write_bytes(self.pbf)
            return path
        elif self.error is not None:
            value = self.error
        else:
            feature = next(
                f for f in self.inventory if f["properties"]["PRUID"] == key[-2:]
            )
            value = {
                "type": "FeatureCollection",
                "features": [
                    {
                        **feature,
                        "geometry": json.loads(
                            shapely.to_geojson(box(-75, 45, -74, 46))
                        ),
                    }
                ],
            }
        path = self.root / key
        path.write_text(json.dumps(value))
        return path


class BoundaryConversionTests(unittest.TestCase):
    def test_named_layer_inventory_error_and_incomplete_geometry(self):
        with tempfile.TemporaryDirectory() as directory:
            fixture = ArcGISFixture(Path(directory))
            members = boundaries.canadian_sources(
                fixture, fixture.year, fixture.product
            )
            self.assertEqual(13, len(members))
            self.assertEqual("territory", members[-1].properties["kind"])
            self.assertEqual("ca-NU", members[-1].membership["catalogID"])
            fixture.pbf = native_polygon_fixture(length=6)
            with self.assertRaisesRegex(
                ValueError, "incomplete against the native polygon"
            ):
                boundaries.canadian_sources(fixture, fixture.year, fixture.product)
            fixture.pbf = native_polygon_fixture(extra_feature=True)
            with self.assertRaisesRegex(
                ValueError, "Expected one ArcGIS protobuf field"
            ):
                boundaries.canadian_sources(fixture, fixture.year, fixture.product)
            fixture.error = {"error": {"code": 500}}
            with self.assertRaisesRegex(ValueError, "incomplete feature"):
                boundaries.canadian_sources(fixture, fixture.year, fixture.product)
            fixture.error = {
                "type": "FeatureCollection",
                "features": [],
                "exceededTransferLimit": True,
            }
            with self.assertRaisesRegex(ValueError, "incomplete feature"):
                boundaries.canadian_sources(fixture, fixture.year, fixture.product)
            fixture.inventory.pop()
            with self.assertRaisesRegex(ValueError, "inventory"):
                boundaries.canadian_sources(fixture, fixture.year, fixture.product)
            fixture = ArcGISFixture(Path(directory), 2026)
            with self.assertRaisesRegex(ValueError, "topology has changed"):
                boundaries.canadian_sources(fixture, fixture.year, fixture.product)

    def test_2026_digital_checks_its_own_native_topology_and_service_layer(self):
        with tempfile.TemporaryDirectory() as temp:
            fixture = ArcGISFixture(Path(temp), 2026, "statcanDigital")
            members = boundaries.canadian_sources(fixture, 2026, "statcanDigital")
            self.assertNotIn("geometryPrecision", fixture.urls["statcanDigital-35"])
            ontario = next(member for member in members if member.code == "ON")
            self.assertEqual(
                ontario.geometry_inputs,
                ("statcanDigital-35", "statcanDigital-35-topology"),
            )
            self.assertTrue(
                all(m.properties["source"] == "statcanDigital" for m in members)
            )
            fixture.pbf = native_polygon_fixture(length=6)
            with self.assertRaisesRegex(ValueError, "incomplete against the native"):
                boundaries.canadian_sources(fixture, 2026, "statcanDigital")
            # A cartographic layer with the same year and inventory cannot stand in for digital.
            original_get = fixture.get

            def wrong_layer(key, url):
                path = original_get(key, url)
                if key.endswith("-service"):
                    path.write_text(
                        path.read_text().replace("lpr_000a26s_e", "lpr_000b26s_e")
                    )
                return path

            fixture.get = wrong_layer
            with self.assertRaisesRegex(ValueError, "Unexpected Canadian release"):
                boundaries.canadian_sources(fixture, 2026, "statcanDigital")

    def test_mismatched_census_and_canadian_identifiers_cannot_join(self):
        tracking = [
            {"countryID": "united-states", "STUSPS": "NY", "GEOID": "36"},
            {"countryID": "canada", "PRUID": "35", "DGUID": "2026A000235"},
        ]
        renamed = [
            {**tracking[0], "NAME": "Earlier Census name"},
            {**tracking[1], "PRENAME": "Earlier label"},
        ]
        boundaries.join_memberships(tracking, list(reversed(renamed)))
        for index, change in ((0, {"GEOID": "37"}), (1, {"DGUID": "2021A000235"})):
            display = tracking.copy()
            display[index] = {**display[index], **change}
            with self.assertRaisesRegex(ValueError, "inventories disagree"):
                boundaries.join_memberships(tracking, display)

    def test_us_archive_validates_all_records_without_converting_untracked_territories(
        self,
    ):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory)
            base = path / "tl_2026_us_state"
            with shapefile.Writer(str(base)) as writer:
                for field in ("STUSPS", "NAME", "STATEFP", "GEOID"):
                    writer.field(field, "C", size=16)
                for index, code in enumerate(sorted(boundaries.US_CODES)):
                    fips = f"{index:02d}"
                    writer.record(code, code, fips, fips)
                    if code in boundaries.UNTRACKED_US_CODES:
                        writer.null()
                    else:
                        writer.poly(
                            [[(-75, 40), (-75, 41), (-74, 41), (-74, 40), (-75, 40)]]
                        )
            base.with_suffix(".prj").write_text(pyproj.CRS.from_epsg(4269).to_wkt())
            archive_path = path / "state.zip"
            with ZipFile(archive_path, "w") as archive:
                for source in path.glob(f"{base.name}.*"):
                    archive.write(source, source.name)
            cache = Mock()
            cache.get.return_value = archive_path
            members, inventory = boundaries.us_members(cache, 2026, "censusTIGER")
            self.assertEqual(52, len(members))
            self.assertEqual(56, len(inventory))
            excluded = {row["STUSPS"] for row in inventory if row["catalogID"] is None}
            self.assertEqual(boundaries.UNTRACKED_US_CODES, excluded)
            with patch.object(boundaries, "US_CODES", boundaries.US_CODES | {"NEW"}):
                with self.assertRaisesRegex(ValueError, "membership changed"):
                    boundaries.us_members(cache, 2026, "censusTIGER")

    def test_replay_rejects_modified_same_size_bytes_without_fetching(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            initial = root / "initial"
            initial.write_bytes(b"abcd")
            expected = boundaries.digest(initial)
            initial.rename(root / expected)
            pins = [
                {
                    "key": "fixture",
                    "url": "https://example.org/data",
                    "sha256": expected,
                    "bytes": 4,
                }
            ]
            cache = boundaries.Replay(root, pins)
            with patch(
                "subprocess.run", side_effect=AssertionError("replay fetched a URL")
            ):
                self.assertEqual(root / expected, cache.get("fixture", pins[0]["url"]))
                (root / expected).write_bytes(b"wxyz")
                with self.assertRaisesRegex(ValueError, "corrupt cached input"):
                    cache.get("fixture", pins[0]["url"])

    def test_only_subdivisions_are_normalized_and_holes_and_islands_survive(self):
        mainland = Polygon(
            [(-101, 40), (-100, 40), (-100, 41), (-101, 41), (-101, 40)],
            [
                [
                    (-100.8, 40.2),
                    (-100.8, 40.6),
                    (-100.4, 40.6),
                    (-100.4, 40.2),
                    (-100.8, 40.2),
                ]
            ],
        )
        island = box(-98.5, 40, -98.4, 40.1)
        neighbor = box(-100, 40, -99, 41)
        members = [
            boundaries.Member(
                "KS",
                boundaries.node("us-KS", "Kansas", "state", "census", "united-states"),
                {},
                MultiPolygon([mainland, island]),
                5070,
                ("archive",),
            ),
            boundaries.Member(
                "MO",
                boundaries.node(
                    "us-MO", "Missouri", "state", "census", "united-states"
                ),
                {},
                neighbor,
                5070,
                ("archive",),
            ),
        ]
        probes = {
            "hole": (-100.6, 40.4),
            "island": (-98.45, 40.05),
            "neighbor": (-99.5, 40.5),
        }
        result = boundaries.convert_subdivisions(
            members, "united-states", probes, "tracking", {"archive": "sha"}
        )
        features, report = result.features, result.report
        self.assertEqual(set(result.certificates), {"us-KS", "us-MO"})
        self.assertEqual(
            result.certificates["us-KS"]["sourceSHA256"], {"archive": "sha"}
        )
        self.assertEqual(["us-KS", "us-MO"], [pair[0]["id"] for pair in features])
        self.assertEqual(
            [result.source_hits[name] for name in probes],
            [result.output_hits[name] for name in probes],
        )
        self.assertEqual(
            {"parts": 2, "holes": 1},
            {k: report["members"]["KS"]["candidate"][k] for k in ("parts", "holes")},
        )
        self.assertNotIn("outline", report)
        kansas, missouri = (feature[1] for feature in features)
        self.assertFalse(kansas.covers(Point(*probes["hole"])))
        self.assertTrue(kansas.covers(Point(*probes["island"])))
        self.assertFalse(kansas.covers(Point(*probes["neighbor"])))
        self.assertTrue(missouri.covers(Point(*probes["neighbor"])))

    def test_new_tracking_source_needs_pins_and_receives_a_displacement_certificate(
        self,
    ):
        member = boundaries.Member(
            "AA",
            boundaries.node("new-AA", "A", "province", "newPublisher", "new"),
            {},
            box(-101, 40, -100, 41),
            5070,
            (),
        )
        args = ([member], "new", {"home": (-100.5, 40.5)}, "tracking")
        with self.assertRaisesRegex(ValueError, "pinned source inputs"):
            boundaries.convert_subdivisions(*args, {})
        member.geometry_inputs = ("new-shape",)
        result = boundaries.convert_subdivisions(*args, {"new-shape": "sha"})
        self.assertEqual(result.source_hits["home"], ["new-AA"])
        self.assertEqual(
            result.certificates["new-AA"]["sourceSHA256"], {"new-shape": "sha"}
        )
        self.assertLessEqual(result.certificates["new-AA"]["upperBoundMetres"], 25)

    def test_digital_seam_repair_only_removes_centimetre_scale_duplicates(self):
        neighbor = box(1, 0, 2, 1)
        group = [Mock(code="ON"), Mock(code="NU")]
        for offset, valid in ((0.01, True), (0.03, False)):
            spike = Polygon([(0, 0), (1, 0), (1 + offset, offset), (1, 1), (0, 1)])
            self.assertFalse(shapely.coverage_is_valid([spike, neighbor]))
            repairs = []
            cleaned = boundaries.repair_digital_seams([spike, neighbor], group, repairs)
            self.assertEqual(shapely.coverage_is_valid(cleaned), valid)
            self.assertEqual(neighbor, cleaned[1])
            if valid:
                self.assertEqual(repairs[0]["nearDuplicateVerticesRemoved"], 1)
                self.assertEqual(repairs[0]["member"], "ON")
            else:
                self.assertFalse(repairs)

    def test_rejects_an_unsplit_antimeridian_edge(self):
        with self.assertRaisesRegex(ValueError, "antimeridian"):
            boundaries.canonical(box(-179, 50, 179, 51))
        split = MultiPolygon([box(178, 50, 179, 51), box(-179, 50, -178, 51)])
        self.assertEqual(2, len(boundaries.canonical(split).geoms))


if __name__ == "__main__":
    unittest.main()
