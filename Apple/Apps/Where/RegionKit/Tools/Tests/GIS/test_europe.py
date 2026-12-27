import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

from shapely.geometry import box

from Apple.Apps.Where.RegionKit.Tools.gis.europe import (
    prepare,
    roles,
    validate_seams,
    validate_tracking,
)


class EuropeTests(unittest.TestCase):
    def test_one_area_per_role(self):
        land = dict(is_land=True, is_territorial=False)
        sea = dict(is_land=False, is_territorial=True)
        both = dict(is_land=True, is_territorial=True)
        self.assertEqual(
            roles(dict(areas=[land, sea])), dict(tracking=sea, display=land)
        )
        self.assertEqual(roles(dict(areas=[both])), dict(tracking=both, display=both))
        for areas in ([land], [sea], [both, land], [both, sea]):
            with self.assertRaisesRegex(ValueError, "exactly one"):
                roles(dict(areas=areas))

        with self.assertRaisesRegex(ValueError, "Boolean"):
            roles(dict(areas=[dict(both, is_land=1)]))

    @patch.dict(sys.modules, {"pyarrow": None})
    def test_incomplete_country_set_fails_before_fetch_or_replay(self):
        pin = json.loads(
            (Path(__file__).resolve().parents[2] / "europe.json").read_bytes()
        )
        countries = pin["countries"]
        missing = countries.pop("gb")
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "europe.json"
            cache = root / "cache"
            output = root / "stage"
            output.mkdir()
            for invalid in (countries, {**countries, "../gb": missing}):
                source.write_text(json.dumps(dict(pin, countries=invalid)))
                for fetch in (False, True):
                    with (
                        self.subTest(fetch=fetch),
                        self.assertRaisesRegex(ValueError, "European countries"),
                    ):
                        prepare(source, cache, output, fetch=fetch)
                    self.assertFalse(cache.exists())
                    self.assertEqual(list(output.iterdir()), [])

    def test_rejects_gap_and_unexpected_contact(self):
        left = box(0, 0, 1, 1)
        right = box(1, 0, 2, 1)
        for role in ("display", "tracking"):
            validate_seams({"at": left, "de": right}, role)
            with self.assertRaisesRegex(ValueError, "Broken .* seam"):
                validate_seams({"at": left, "de": box(1.0000001, 0, 2, 1)}, role)
            with self.assertRaisesRegex(ValueError, "Unexpected .* contact"):
                validate_seams({"at": left, "gb": right}, role)

    def test_only_reviewed_overlaps_survive(self):
        a = box(6, 45, 7, 46)
        b = box(6.8, 45, 8, 46)
        validate_tracking({"fr": a, "it": b})
        with self.assertRaisesRegex(ValueError, "Unexpected overlap"):
            validate_tracking({"fr": a, "ch": b})
        with self.assertRaisesRegex(ValueError, "Missing reviewed overlap"):
            validate_tracking({"fr": a, "it": box(7.1, 45, 8, 46)})
