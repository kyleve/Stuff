from datetime import datetime, timezone
from pathlib import Path
import plistlib
import tempfile
import unittest

from Tools.InstallerKit.signing_profiles import (
    read_profile,
    validate_profiles,
    write_export_options,
)
from Tools.InstallerKit.Tests.Support.where_distribution_fixtures import (
    BUNDLE_IDS,
    TARGET_NAMES,
    profile,
)


NOW = datetime(2026, 1, 1, tzinfo=timezone.utc)


class WhereSigningTests(unittest.TestCase):
    def test_manual_export_uses_only_validated_bundle_ids_and_uuids(self):
        decoded = {name: profile(i) for i, name in enumerate(TARGET_NAMES)}
        profiles = validate_profiles(decoded, "TESTTEAM01", NOW)
        with tempfile.TemporaryDirectory() as temporary:
            destination = Path(temporary) / "ExportOptions.plist"
            write_export_options(destination, profiles, None)
            content = destination.read_bytes()
            self.assertNotIn(b"fixture-device", content)
            export = plistlib.loads(content)
            self.assertEqual(export["method"], "ad-hoc")
            self.assertNotIn("iCloudContainerEnvironment", export)
            self.assertEqual(export["signingStyle"], "manual")
            self.assertEqual(export["teamID"], "TESTTEAM01")
            self.assertEqual(
                export["provisioningProfiles"],
                {bundle: profile(i)["UUID"] for i, bundle in enumerate(BUNDLE_IDS)},
            )

    def test_rejects_expired_development_enterprise_store_and_wildcard_profiles(self):
        mutations = [
            {"ExpirationDate": datetime(2025, 1, 1)},
            {"Entitlements": {**profile(0)["Entitlements"], "get-task-allow": True}},
            {"ProvisionsAllDevices": True},
            {"ProvisionedDevices": []},
            {"ApplicationIdentifierPrefix": "TESTTEAM01"},
            {"UUID": "invalid; command"},
            {
                "Entitlements": {
                    "get-task-allow": False,
                    "application-identifier": "TESTTEAM01.*",
                }
            },
        ]
        for mutation in mutations:
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                read_profile(TARGET_NAMES[0], {**profile(0), **mutation}, NOW)

    def test_rejects_profiles_that_cannot_be_used_together(self):
        for mutation in (
            {"TeamIdentifier": ["OTHERTEAM1"]},
            {"ProvisionedDevices": ["different-device"]},
            {"UUID": profile(0)["UUID"]},
            {"Entitlements": profile(0)["Entitlements"]},
        ):
            decoded = {name: profile(i) for i, name in enumerate(TARGET_NAMES)}
            decoded["WhereWidgets"].update(mutation)
            with self.subTest(mutation=mutation), self.assertRaises(ValueError):
                validate_profiles(decoded, "TESTTEAM01", NOW)
        with self.assertRaisesRegex(ValueError, "configured team"):
            validate_profiles({"Where": profile(0)}, "OTHERTEAM1", NOW)
