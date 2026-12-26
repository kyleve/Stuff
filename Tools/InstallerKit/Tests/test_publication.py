"""The publisher binds one run to one bounded upload, even across a catalog read."""

from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, patch

from Tools.InstallerKit.distribution_policy import Publication
from Tools.InstallerKit.installer_apps import load_app
from Tools.InstallerKit.publication import check_build, read_ipa
from Tools.InstallerKit.Tests.Support.catalog_fixtures import (
    FEED_URL,
    REPO,
    where_catalog,
)
from Tools.InstallerKit.Tests.Support.where_distribution_fixtures import (
    PRODUCT_MISMATCHES,
    RUN_MISMATCHES,
    SHA,
    WIDGET_PROFILE,
    publication_stamps,
    write_ipa,
)


class PublicationTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.ipa = Path(temporary.name) / "app.ipa"
        self.app = load_app("where")

    def check(self, load_catalog):
        return check_build(
            self.ipa,
            self.app,
            Publication(SHA, 42),
            repository=REPO,
            run="12",
            attempt="1",
            feed_url=FEED_URL,
            load_catalog=load_catalog,
        )

    def test_wrong_or_missing_run_fields_fail_before_reading_the_catalog(self):
        for field, value in [*RUN_MISMATCHES.items(), ("InstallerAttempt", None)]:
            with self.subTest(field=field, value=value):
                stamps = publication_stamps()
                if value is None:
                    del stamps[field]
                else:
                    stamps[field] = value
                write_ipa(self.ipa, stamps)
                with self.assertRaisesRegex(ValueError, field):
                    self.check(
                        lambda: self.fail("Read catalog before verifying the run")
                    )

    def test_only_a_newer_release_can_supersede_product_checks(self):
        wrong_products = {
            **PRODUCT_MISMATCHES,
            "CFBundleVersion": "1-beta",
            "CFBundleShortVersionString": "unknown",
            "MinimumOSVersion": "bad",
        }
        cases = [
            ({key: value}, None, ValueError) for key, value in wrong_products.items()
        ]
        cases.extend([({}, WIDGET_PROFILE, KeyError), ({}, None, None)])
        for changes, omitted, failure in cases:
            write_ipa(self.ipa, {**publication_stamps(), **changes}, omit=omitted)
            for accepted in (13, 12, 11):
                with self.subTest(changes=changes, omitted=omitted, accepted=accepted):
                    load = Mock(return_value=where_catalog(accepted))
                    if accepted == 13:
                        self.assertIsNone(self.check(load))
                    elif failure:
                        with self.assertRaises(failure):
                            self.check(load)
                    else:
                        checked = self.check(load)
                        self.assertIsNotNone(checked)
                        self.assertEqual(checked.contents, self.ipa.read_bytes())
                    load.assert_called_once_with()

    def test_later_attempt_of_the_same_run_supersedes_the_archive(self):
        write_ipa(self.ipa, publication_stamps())
        self.assertIsNone(self.check(lambda: where_catalog(12, attempt=2)))

    @patch("Tools.InstallerKit.github_releases.MAX_IPA_BYTES", 8)
    def test_only_nonempty_files_strictly_below_the_limit_can_be_read(self):
        self.ipa.write_bytes(b"1234567")
        self.assertEqual(read_ipa(self.ipa), b"1234567")
        for size in (0, 8, 9):
            with self.subTest(size=size):
                self.ipa.write_bytes(bytes(size))
                with self.assertRaisesRegex(ValueError, "nonempty"):
                    read_ipa(self.ipa)

    def test_a_file_that_shrinks_or_grows_during_the_read_is_rejected(self):
        for size in (6, 8):
            with self.subTest(size=size):
                self.ipa.write_bytes(bytes(size))
                with patch("Tools.InstallerKit.publication.os.fstat") as stat:
                    stat.return_value.st_size = 7
                    with self.assertRaisesRegex(ValueError, "changed length"):
                        read_ipa(self.ipa)
