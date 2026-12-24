"""Check the installed contract without relying on the repository's import path."""

import unittest

from installer_catalog.catalog import read_catalog
from installer_catalog.installation import manifest_url


class CatalogTests(unittest.TestCase):
    def test_unknown_schema_and_duplicate_identities_are_rejected(self):
        app = {
            "id": "sample",
            "name": "Sample",
            "bundleIdentifier": "org.example.app",
            "channels": [],
        }
        for value in (
            {"schemaVersion": 2, "apps": []},
            {"schemaVersion": 3, "apps": [app, dict(app, id="other")]},
        ):
            with self.subTest(value=value), self.assertRaises(ValueError):
                read_catalog(value)

    def test_exact_manifest_is_relative_to_the_feed_directory(self):
        self.assertEqual(
            manifest_url(
                "https://example.org/nightly/updates.json",
                "sample",
                "pr-13",
                {"run": 2, "attempt": 3},
            ),
            "https://example.org/nightly/manifests/sample/pr-13/2-3.plist",
        )
