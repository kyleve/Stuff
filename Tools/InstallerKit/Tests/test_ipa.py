"""Inspect synthetic Where IPAs without signing configuration or service clients."""

import io
import unittest
from zipfile import ZipFile

from Tools.InstallerKit.distribution_policy import Publication
from Tools.InstallerKit.installer_apps import checkout_reader, registration
from Tools.InstallerKit.ipa import open_for_run
from Tools.InstallerKit.Tests.Support.where_distribution_fixtures import (
    SHA,
    publication_stamps,
    write_ipa,
)


class IPAInspectionTests(unittest.TestCase):
    def setUp(self):
        self.registration = registration("where", checkout_reader())
        self.app = self.registration.app

    def inspect(self, stream):
        return open_for_run(
            stream,
            self.app,
            Publication(SHA, 42),
            repository="fixture/Stuff",
            run="12",
            attempt="1",
            feed_url="https://fixture.github.io/Stuff/updates.json",
        )

    def test_run_is_checked_on_entry_and_product_requires_a_live_inspection(self):
        stream = io.BytesIO()
        stamps = publication_stamps()
        write_ipa(stream, stamps)
        with self.inspect(stream) as inspection:
            self.assertEqual(inspection.check_product().short_version, "0.9.2")
        with self.assertRaisesRegex(ValueError, "inspection has ended"):
            inspection.check_product()

        del stamps["InstallerAttempt"]
        stream = io.BytesIO()
        write_ipa(stream, stamps)
        with self.assertRaisesRegex(ValueError, "InstallerAttempt"):
            with self.inspect(stream):
                self.fail("A missing stamp must prevent even the catalog check")

    def test_product_requirements_cannot_change_during_the_catalog_check(self):
        stream = io.BytesIO()
        write_ipa(stream, {**publication_stamps(), "WhereAudience": "beta"})
        with self.inspect(stream) as inspection:
            with self.assertRaises(TypeError):
                self.app.required_info["WhereAudience"] = "beta"
            self.registration.fields["requiredInfo"]["WhereAudience"] = "beta"
            with self.assertRaisesRegex(ValueError, "WhereAudience"):
                inspection.check_product()

    def test_every_signed_bundle_needs_nonempty_signing_resources(self):
        for bundle in (
            "Payload/Where.app",
            "Payload/Where.app/PlugIns/WhereShareExtension.appex",
        ):
            for resource in (
                "embedded.mobileprovision",
                "_CodeSignature/CodeResources",
            ):
                name = f"{bundle}/{resource}"
                with self.subTest(name=name):
                    stream = io.BytesIO()
                    write_ipa(stream, publication_stamps(), omit=name)
                    with ZipFile(stream, "a") as archive:
                        archive.writestr(name, b"")
                    with self.inspect(stream) as inspection:
                        with self.assertRaisesRegex(ValueError, "signing resource"):
                            inspection.check_product()
