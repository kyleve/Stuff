"""Signing settings come from the selected project and rules from the controller."""

import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.InstallerKit import signing_project as signing
from Tools.InstallerKit.installer_apps import load_app, SIGNING_REGISTRY
from Tools.InstallerKit.Tests.Support.where_distribution_fixtures import (
    TARGET_NAMES,
    BUNDLE_IDS,
)


def rows():
    return [
        {
            "target": name,
            "buildSettings": {
                "PRODUCT_BUNDLE_IDENTIFIER": bundle,
                "WHERE_AUDIENCE": "development",
            },
        }
        for name, bundle in zip(TARGET_NAMES, BUNDLE_IDS)
    ]


class SigningProjectTests(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory(prefix="source ü ")
        self.addCleanup(directory.cleanup)
        self.source = Path(directory.name)
        self.workspace = self.source / "StuffApps.xcworkspace"
        self.workspace.mkdir()
        self.project = self.source / "Apps/Stuff.xcodeproj"
        self.project.mkdir(parents=True)
        self.where = load_app("where")
        self.descriptor = json.loads(SIGNING_REGISTRY.read_text())["where"]
        self.registration = signing.registered_project(self.where, self.descriptor)

    def test_unsigned_check_uses_only_present_apps_and_their_own_settings(self):
        reader = self.source / "Apple/Apps/MrReview"
        (reader / "Tools").mkdir(parents=True)
        listed = {"workspace": {"schemes": ["Where Development", "MrReview"]}}
        with patch.object(signing, "xcode", side_effect=[rows(), listed]):
            self.assertEqual(
                signing.check(self.source),
                {"where": dict(zip(TARGET_NAMES, BUNDLE_IDS))},
            )

        (reader / "App").mkdir()
        invalid = [
            {"target": "MrReview", "buildSettings": {"PRODUCT_BUNDLE_IDENTIFIER": "*"}}
        ]
        with patch.object(signing, "xcode", side_effect=[rows(), listed, invalid]):
            with self.assertRaisesRegex(ValueError, "MrReview: expected an explicit"):
                signing.check(self.source)

    def test_links_and_files_are_not_absent_apps(self):
        app = load_app("mrreview")
        component = self.source / "Apple"
        component.symlink_to(self.source / "missing")
        with self.assertRaisesRegex(ValueError, "real directory"):
            signing.source_present(self.source, app)
        component.unlink()
        component.touch()
        with self.assertRaisesRegex(ValueError, "real directory"):
            signing.source_present(self.source, app)

    def test_root_package_project_and_other_schemes_cannot_stand_in(self):
        with patch.object(
            signing,
            "xcode",
            side_effect=[rows(), {"workspace": {"schemes": ["Where Beta"]}}],
        ):
            with self.assertRaisesRegex(ValueError, "Where Development"):
                signing.check(self.source)
        self.project.rename(self.source / "Stuff.xcodeproj")
        with self.assertRaisesRegex(ValueError, "Apps/Stuff.xcodeproj"):
            signing.check(self.source)

    def test_registration_needs_unambiguous_targets_and_profile_keys(self):
        first, second, *_ = self.descriptor["targets"]
        for targets in (
            [],
            [first, {**second, "name": first["name"]}],
            [first, {**second, "environment_key": first["environment_key"]}],
        ):
            with self.subTest(targets=targets), self.assertRaises(ValueError):
                signing.registered_project(
                    self.where, {**self.descriptor, "targets": targets}
                )

    def test_requirements_cannot_mask_signing_rules_or_match_an_absent_value(self):
        for key in (
            "CODE_SIGN_STYLE",
            "PROVISIONING_PROFILE_SPECIFIER",
            "DEVELOPMENT_TEAM",
            "PRODUCT_BUNDLE_IDENTIFIER",
            "MISSING",
        ):
            with self.subTest(key=key), self.assertRaises(ValueError):
                signing.registered_project(
                    self.where,
                    {
                        **self.descriptor,
                        "required_settings": {
                            key: None if key == "MISSING" else "alternate"
                        },
                    },
                )

    def test_one_explicit_bundle_per_target_regardless_of_xcode_order(self):
        original = rows()
        self.assertEqual(
            signing.checked_identifiers(self.registration, original[::-1]),
            dict(zip(TARGET_NAMES, BUNDLE_IDS)),
        )
        for settings in (
            original[:-1],
            original + [original[0]],
            original + [{"target": "Surprise"}],
        ):
            with self.subTest(settings=settings), self.assertRaises(ValueError):
                signing.checked_identifiers(self.registration, settings)
        for bundle in ("com.stuff.*", BUNDLE_IDS[0]):
            original[1]["buildSettings"]["PRODUCT_BUNDLE_IDENTIFIER"] = bundle
            with self.subTest(bundle=bundle), self.assertRaises(ValueError):
                signing.checked_identifiers(self.registration, original)

    def test_requirements_apply_to_each_extension(self):
        for value in (None, "production"):
            settings = rows()
            widget = settings[1]["buildSettings"]
            if value is None:
                del widget["WHERE_AUDIENCE"]
            else:
                widget["WHERE_AUDIENCE"] = value
            with (
                self.subTest(value=value),
                self.assertRaisesRegex(
                    ValueError, "WhereWidgets: unexpected WHERE_AUDIENCE"
                ),
            ):
                signing.checked_identifiers(self.registration, settings)
