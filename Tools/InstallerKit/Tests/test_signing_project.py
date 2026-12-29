"""Signing settings come from the selected project and rules from the controller."""

from contextlib import redirect_stderr, redirect_stdout
from dataclasses import replace
from datetime import datetime, timezone
from io import StringIO
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

from Tools.InstallerKit import signing_project as signing
from Tools.InstallerKit.Tests.Support.registrations import (
    ROOT,
    copy_settings,
    settings as product_settings,
    write_json,
)
from Tools.InstallerKit.signing_profiles import validate_profiles
from Tools.InstallerKit.Tests.Support.where_distribution_fixtures import (
    TARGET_NAMES,
    BUNDLE_IDS,
    WHERE_APP,
    profile,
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


class ProjectFixture(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory(prefix="source ü ")
        self.addCleanup(directory.cleanup)
        self.source = Path(directory.name)
        self.workspace = self.source / "StuffApps.xcworkspace"
        self.workspace.mkdir()
        self.project = self.source / "Apps/Stuff.xcodeproj"
        self.project.mkdir(parents=True)


class SigningProjectTests(ProjectFixture):
    def test_unsigned_check_uses_only_present_apps_and_their_own_settings(self):
        copy_settings(self.source, "Where", "MrReview")
        listed = {"workspace": {"schemes": ["Where Development", "MrReview"]}}
        invalid = [
            {"target": "MrReview", "buildSettings": {"PRODUCT_BUNDLE_IDENTIFIER": "*"}}
        ]
        with patch.object(
            signing, "xcode", side_effect=[rows(), listed, rows(), listed, invalid]
        ):
            self.assertEqual(
                signing.check(self.source, controller=self.source),
                {"where": dict(zip(TARGET_NAMES, BUNDLE_IDS))},
            )
            (self.source / "Apple/Apps/MrReview/App").mkdir()
            with self.assertRaisesRegex(ValueError, "MrReview: expected an explicit"):
                signing.check(self.source, controller=self.source)

    def test_settings_alone_cannot_satisfy_explicit_signing(self):
        copy_settings(self.source, "MrReview")
        args = ["resolve", "--app", "mrreview", "--source", str(self.source)]
        with (
            redirect_stdout(StringIO()) as output,
            redirect_stderr(StringIO()) as errors,
            patch.object(signing, "generate", side_effect=AssertionError),
        ):
            self.assertEqual(signing.main(args), 1)
        self.assertEqual(output.getvalue(), "")
        self.assertIn("mrreview: missing requested app source", errors.getvalue())

    def test_absent_source_does_not_hide_invalid_signing_settings(self):
        copy_settings(self.source, "MrReview")
        path = self.source / product_settings("MrReview") / "signing.json"
        descriptor = json.loads(path.read_text())
        write_json(path, {**descriptor, "scheme": ""})
        with self.assertRaisesRegex(ValueError, "mrreview: expected a scheme"):
            signing.check(self.source, controller=self.source)

    def test_links_and_files_are_not_absent_apps(self):
        app = replace(WHERE_APP, source_directory="Apple/Apps/Example/App")
        component = self.source / "Apple"
        component.symlink_to(self.source / "missing")
        with self.assertRaisesRegex(ValueError, "real directory"):
            signing.source_present(self.source, app)
        component.unlink()
        component.touch()
        with self.assertRaisesRegex(ValueError, "real directory"):
            signing.source_present(self.source, app)


class WhereSigningRuleTests(ProjectFixture):
    def setUp(self):
        super().setUp()
        # A broken starting descriptor must fail before a case expects a bad edit.
        self.descriptor = json.loads(
            (ROOT / product_settings("Where") / "signing.json").read_text()
        )
        self.registration = signing.registered_project(WHERE_APP, self.descriptor)

    def test_root_package_project_and_other_schemes_cannot_stand_in(self):
        with patch.object(
            signing,
            "xcode",
            side_effect=[rows(), {"workspace": {"schemes": ["Where Beta"]}}],
        ):
            with self.assertRaisesRegex(ValueError, "Where Development"):
                signing.inspect_project(self.source, self.registration)
        self.project.rename(self.source / "Stuff.xcodeproj")
        with self.assertRaisesRegex(ValueError, "Apps/Stuff.xcodeproj"):
            signing.inspect_project(self.source, self.registration)

    def test_registration_needs_unambiguous_targets_and_profile_keys(self):
        first, second, *_ = self.descriptor["targets"]
        for targets in (
            [],
            [first, {**second, "name": first["name"]}],
            [first, {**second, "environment_key": first["environment_key"]}],
        ):
            with self.subTest(targets=targets), self.assertRaises(ValueError):
                signing.registered_project(
                    WHERE_APP, {**self.descriptor, "targets": targets}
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
                    WHERE_APP,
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

    def test_signed_project_must_keep_the_configured_team_and_profile_settings(self):
        team = "TESTTEAM01"
        decoded = {name: profile(i) for i, name in enumerate(TARGET_NAMES)}
        profiles = validate_profiles(decoded, team, datetime.now(timezone.utc))
        settings = rows()
        for row in settings:
            row["buildSettings"]["DEVELOPMENT_TEAM"] = team
        signing.checked_identifiers(self.registration, settings, team=team)
        widget = settings[1]["buildSettings"]
        with patch.dict(widget, PROVISIONING_PROFILE_SPECIFIER="stale"):
            with self.assertRaisesRegex(ValueError, "TUIST_WHERE_ADHOC_WIDGET_PROFILE"):
                signing.checked_identifiers(self.registration, settings, team=team)
        widget["DEVELOPMENT_TEAM"] = "OTHERTEAM1"
        with self.assertRaisesRegex(ValueError, "DEVELOPMENT_TEAM"):
            signing.checked_identifiers(self.registration, settings, team=team)
        widget["DEVELOPMENT_TEAM"] = team
        for row in settings:
            row["buildSettings"].update(
                CODE_SIGN_STYLE="Manual",
                PROVISIONING_PROFILE_SPECIFIER=decoded[row["target"]]["UUID"],
            )

        def recheck():
            return signing.checked_identifiers(
                self.registration, settings[::-1], team=team, profiles=profiles
            )

        self.assertEqual(recheck(), dict(zip(TARGET_NAMES, BUNDLE_IDS)))
        for key in widget:
            with self.subTest(key=key), patch.dict(widget, {key: "com.example.other"}):
                with self.assertRaisesRegex(ValueError, key):
                    recheck()

    def test_match_results_must_cover_exactly_the_requested_targets(self):
        for targets in (TARGET_NAMES[:-1], (*TARGET_NAMES, "Extra")):
            with (
                self.subTest(targets=targets),
                self.assertRaisesRegex(ValueError, "each signing target"),
            ):
                signing.prepare(
                    self.source,
                    self.registration,
                    "TESTTEAM01",
                    dict.fromkeys(targets),
                    self.source,
                )


class ProfileDecoderTests(ProjectFixture):
    def test_decoder_failure_hides_private_paths_and_both_streams(self):
        security = self.source / "security"
        # A decoder can also exit successfully and give the parser a malformed
        # document. Its exception text can include data from the private profile.
        security.write_text(
            '#!/bin/sh\necho \'<?xml version="1.0" encoding="private-encoding"?><plist/>\'\n'
            'echo private-error >&2\nexit "$CODE"\n'
        )
        security.chmod(0o755)
        requests = {
            name: {"bundle": bundle, "path": "/private-profile"}
            for name, bundle in zip(TARGET_NAMES, BUNDLE_IDS)
        }
        command = [
            sys.executable,
            "-B",
            "-S",
            "-m",
            "Tools.InstallerKit.signing_project",
            "prepare",
            "--app",
            "where",
            "--source",
            self.source,
            "--directory",
            self.source,
        ]
        for code in ("0", "2"):
            with self.subTest(code=code):
                result = subprocess.run(
                    command,
                    env={
                        **os.environ,
                        "PATH": str(self.source),
                        "TUIST_DEVELOPMENT_TEAM": "TESTTEAM01",
                        "CODE": code,
                    },
                    input=json.dumps(requests),
                    capture_output=True,
                    text=True,
                )
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(result.stdout, "")
                self.assertIn("Where: could not decode", result.stderr)
                self.assertNotIn("private-", result.stderr)
