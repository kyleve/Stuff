import unittest

from shapely.geometry import box

from europe import roles, validate_tracking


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

    def test_only_reviewed_overlaps_survive(self):
        a = box(6, 45, 7, 46)
        b = box(6.8, 45, 8, 46)
        validate_tracking({"fr": a, "it": b})
        with self.assertRaisesRegex(ValueError, "Unexpected overlap"):
            validate_tracking({"fr": a, "ch": b})
        with self.assertRaisesRegex(ValueError, "Missing reviewed overlap"):
            validate_tracking({"fr": a, "it": box(7.1, 45, 8, 46)})
