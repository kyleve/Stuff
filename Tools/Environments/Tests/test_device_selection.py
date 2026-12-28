"""Exercise the devicectl policy on captured field shapes, without a device."""

import unittest

from Tools.Environments.device_selection import select_device


def row(identifier, name, *, platform="iOS", reality="physical", udid=None):
    return {
        "identifier": identifier,
        "properties": {
            "hardware": {"reality": reality, "platform": platform, "udid": udid},
            "state": {"name": name},
            "connection": {"state": "connected"},
        },
    }


def inventory(*rows):
    return {"result": {"devices": list(rows)}}


class DeviceSelectionTests(unittest.TestCase):
    def test_exact_name_udid_or_identifier_selects_one_physical_device(self):
        phone = row("first", "Kai's iPhone", udid="hardware")
        devices = inventory(
            phone, row(None, "Tablet", platform="iPadOS", udid="tablet-id")
        )
        for term in ("  FIRST ", "hardware", "KAI'S IPHONE"):
            self.assertEqual(select_device(devices, term).identifier, "first")
        self.assertEqual(select_device(devices, "Tablet").identifier, "tablet-id")
        with self.assertRaisesRegex(ValueError, "No physical"):
            select_device(devices, "iPhone")
        with self.assertRaisesRegex(ValueError, r"(?s)Multiple.*first.*tablet-id"):
            select_device(devices)

    def test_devices_of_other_platforms_and_simulators_are_never_installed(self):
        others = [
            row("a", "Watch", platform="watchOS"),
            row("b", "Simulator", reality="simulated"),
        ]
        with self.assertRaisesRegex(ValueError, "No physical"):
            select_device(inventory(*others))
        self.assertEqual(
            select_device(inventory(*others, row("id", "Phone"))).identifier, "id"
        )

    def test_matching_a_name_cannot_disambiguate_an_identifier_sent_to_devicectl(self):
        phone = row("first", "Work", udid="hardware")
        for collision in (
            row("FIRST", "Home"),
            row(None, "Home", udid="FIRST"),
            row("other", "Home", udid="hardware"),
        ):
            with (
                self.subTest(collision=collision),
                self.assertRaisesRegex(ValueError, "Repeated"),
            ):
                select_device(inventory(phone, collision), "Work")

    def test_an_incomplete_inventory_cannot_make_a_selection_look_unique(self):
        for invalid in (
            None,
            {},
            {"properties": {"hardware": {"platform": None, "reality": None}}},
            row(None, "Tablet"),
            row(7, "Phone"),
            row("second", ["invalid"]),
        ):
            with self.subTest(invalid=invalid), self.assertRaises(ValueError):
                select_device(inventory(row("one", "Phone"), invalid))
