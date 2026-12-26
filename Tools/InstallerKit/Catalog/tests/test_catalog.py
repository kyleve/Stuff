"""Check the installed contract without relying on the repository's import path."""

import unittest
from pathlib import Path

from installer_catalog.catalog import validate_and_encode_feed, read_catalog
from installer_catalog.installation import asset_url, manifest_url, installation_files
from installer_catalog.registration import registered_sites
from installer_catalog.website import website


REPO = "example/Stuff"
URL = "https://example.org/nightly/updates.json"


def release(run):
    identity = {"run": run, "attempt": 1}
    return {
        "id": identity,
        "manifestURL": manifest_url(URL, "sample", "main", identity),
        "ipaURL": asset_url(REPO, "sample", "main", identity),
        "bundleVersion": "12",
        "publishedAt": "2026-10-18T20:15:00Z",
        "sha": "a" * 40,
        "commits": [{"sha": "a" * 40, "subject": "Correction"}],
        "historyChanged": False,
    }


def catalog(active=True):
    app = {
        "id": "sample",
        "name": "Sample",
        "bundleIdentifier": "org.example.app",
        "channels": [
            {"name": "main", "active": active, "releases": [release(2), release(1)]}
        ],
    }
    return {"schemaVersion": 3, "apps": [app]}


class CatalogTests(unittest.TestCase):
    def test_unknown_schema_and_duplicate_identities_are_rejected(self):
        with self.assertRaisesRegex(ValueError, "Unsupported update catalog"):
            read_catalog({"schemaVersion": 2, "apps": []})
        app = catalog()["apps"][0]
        for other in (
            dict(app, id="other"),
            dict(app, bundleIdentifier="org.other.app"),
        ):
            with (
                self.subTest(other=other),
                self.assertRaisesRegex(ValueError, "Duplicate installer"),
            ):
                read_catalog({"schemaVersion": 3, "apps": [app, other]})

    def test_duplicate_channels_and_unordered_or_empty_active_releases_fail(self):
        value = catalog()
        app = value["apps"][0]
        channel = app["channels"][0]
        for channels, reason in (
            ([channel, channel], "Duplicate update channels"),
            ([dict(channel, releases=[release(1), release(2)])], "newest first"),
            ([dict(channel, releases=[release(2), release(2)])], "unique"),
            ([dict(channel, releases=[])], "Active channel has no releases"),
        ):
            app["channels"] = channels
            with (
                self.subTest(reason=reason),
                self.assertRaisesRegex(ValueError, reason),
            ):
                validate_and_encode_feed(value, REPO, URL, {})

    def test_release_metadata_must_identify_the_exact_build_before_rendering(self):
        other_app = manifest_url(URL, "other", "main", {"run": 2, "attempt": 1})
        for field, invalid, reason in (
            ("manifestURL", other_app, "Manifest URL"),
            ("manifestURL", release(1)["manifestURL"], "Manifest URL"),
            ("manifestURL", "https://evil.example/manifest.plist", "Manifest URL"),
            ("bundleVersion", "not-a-version", "CFBundleVersion"),
            ("sha", "<script>", "Invalid build commit"),
            (
                "buildDetails",
                {"version": "0.9.2", "minimumOSVersion": "27", "sizeBytes": -1},
                "sizeBytes",
            ),
            (
                "publishedAt",
                '2026-10-18T00:00:00Z" onmouseover="bad',
                "Publication date",
            ),
        ):
            value = catalog()
            value["apps"][0]["channels"][0]["releases"][0][field] = invalid
            with (
                self.subTest(field=field, invalid=invalid),
                self.assertRaisesRegex(ValueError, reason),
            ):
                validate_and_encode_feed(value, REPO, URL, {})

    def test_commit_links_reject_invalid_identity_and_subject_before_rendering(self):
        for changes in ({"sha": "../../bad"}, {"subject": {"html": "bad"}}):
            value = catalog()
            value["apps"][0]["channels"][0]["releases"][0]["commits"][0].update(changes)
            with (
                self.subTest(changes=changes),
                self.assertRaisesRegex(ValueError, "Invalid commit"),
            ):
                validate_and_encode_feed(value, REPO, URL, {})

    def test_older_and_retired_builds_must_still_decode_on_installed_clients(self):
        for changes in (
            {"baseSHA": "invalid"},
            {"historyChanged": 1},
            {"commits": [{"sha": "x" * 40, "subject": "Invalid SHA"}]},
            {"commits": [{"sha": "b" * 40, "subject": 1}]},
            {"commits": [{"sha": "b" * 40, "subject": "Repeated"}] * 2},
            {"publishedAt": "2026-02-29T11:11:11Z"},
            {"publishedAt": "２０２６-10-18T11:11:11Z"},
            {
                "buildDetails": {
                    "version": "1",
                    "minimumOSVersion": "27",
                    "sizeBytes": 2**63,
                }
            },
            {"manifestURL": release(2)["manifestURL"]},
            {"ipaURL": release(2)["ipaURL"]},
            {"pullRequestTitle": "Not a PR"},
        ):
            for active in (True, False):
                value = catalog(active)
                value["apps"][0]["channels"][0]["releases"][-1].update(changes)
                with (
                    self.subTest(active=active, changes=changes),
                    self.assertRaises(ValueError),
                ):
                    validate_and_encode_feed(value, REPO, URL, {})

    def test_registration_owns_both_id_and_bundle_identity(self):
        app = catalog()["apps"][0]
        for registration in (
            dict(app, id="other"),
            dict(app, bundleIdentifier="org.other"),
        ):
            with (
                self.subTest(registration=registration),
                self.assertRaisesRegex(ValueError, "bundle identifier"),
            ):
                validate_and_encode_feed(
                    catalog(), REPO, URL, registered_sites([registration])
                )

    def test_feed_limit_counts_utf8_bytes_even_for_retired_builds(self):
        value = catalog(active=False)
        value["apps"][0]["name"] = "Résumé"
        size = len(validate_and_encode_feed(value, REPO, URL, {}))
        value["apps"][0]["name"] += "x" * (1_000_000 - size)
        self.assertEqual(len(validate_and_encode_feed(value, REPO, URL, {})), 1_000_000)
        value["apps"][0]["name"] += "!"
        with self.assertRaisesRegex(ValueError, "byte limit"):
            validate_and_encode_feed(value, REPO, URL, {})

    def test_run_ids_must_fit_the_native_client_and_display_without_rounding(self):
        value = catalog()
        channel = value["apps"][0]["channels"][0]
        channel["releases"][0] = release(2**64 - 1)
        validate_and_encode_feed(value, REPO, URL, {})
        channel["releases"][0] = release(2**64)
        with self.assertRaisesRegex(ValueError, "UInt64"):
            validate_and_encode_feed(value, REPO, URL, {})
        channel["releases"][0] = release(2**53 - 1)
        web, _ = website(value, REPO, URL, {}, Path.cwd())
        shown = web["apps"][0]["channels"][0]["release"]
        self.assertEqual(shown["id"]["run"], 2**53 - 1)
        channel["releases"][0] = release(2**53)
        with self.assertRaisesRegex(ValueError, "safe integer"):
            website(value, REPO, URL, {}, Path.cwd())

    def test_progress_cannot_supersede_the_same_or_a_newer_release(self):
        value = catalog()
        channel = value["apps"][0]["channels"][0]
        for run, reason in (
            ("../other", "build identity"),
            (0, "build identity"),
            (True, "build identity"),
            (1, "newest first"),
            (2, "newest first"),
            (2**64, "build identity"),
        ):
            channel["buildStatus"] = {
                "id": {"run": run, "attempt": 1},
                "state": "failed",
                "sha": "b" * 40,
            }
            with self.subTest(run=run), self.assertRaisesRegex(ValueError, reason):
                validate_and_encode_feed(value, REPO, URL, {})

    def test_website_receives_only_the_latest_display_fields(self):
        value = catalog()
        latest = value["apps"][0]["channels"][0]["releases"][0]
        latest["commits"][0]["ignored"] = "ignored"
        feed = validate_and_encode_feed(value, REPO, URL, {})
        files = dict(installation_files(value, feed))
        self.assertEqual(
            set(files),
            {
                "updates.json",
                "manifests/sample/main/1-1.plist",
                "manifests/sample/main/2-1.plist",
            },
        )
        web, artwork = website(value, REPO, URL, {}, Path.cwd())
        self.assertEqual(artwork, {})
        channel = web["apps"][0]["channels"][0]
        self.assertEqual(channel["release"]["id"], latest["id"])
        self.assertNotIn("releases", channel)
        self.assertNotIn("manifestURL", channel["release"])
        self.assertNotIn("ipaURL", channel["release"])
        self.assertNotIn("ignored", channel["release"]["commits"][0])
