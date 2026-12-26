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

    def test_which_checks_can_a_newer_release_supersede(self):
        # One change per archive. Columns correspond to accepted runs 13, 12, 11.
        wrong_products = {
            **PRODUCT_MISMATCHES,
            "CFBundleVersion": "1-beta",
            "CFBundleShortVersionString": "unknown",
            "MinimumOSVersion": "bad",
        }
        cases = [
            *(
                (key, value, None, ("wrong run",) * 3)
                for key, value in RUN_MISMATCHES.items()
            ),
            *(
                (key, value, None, ("skip", "reject", "reject"))
                for key, value in wrong_products.items()
            ),
            (None, None, WIDGET_PROFILE, ("skip", "reject", "reject")),
            (None, None, None, ("skip", "accept", "accept")),
        ]
        for key, value, omitted, expected in cases:
            stamps = publication_stamps()
            if key:
                stamps[key] = value
            write_ipa(self.ipa, stamps, omit=omitted)
            for accepted, outcome in zip((13, 12, 11), expected):
                with self.subTest(change=key or omitted or "valid", accepted=accepted):
                    load = Mock(return_value=where_catalog(accepted))
                    if outcome == "wrong run":
                        with self.assertRaisesRegex(ValueError, key):
                            self.check(load)
                        load.assert_not_called()
                        continue
                    if outcome == "reject":
                        with self.assertRaises(KeyError if omitted else ValueError):
                            self.check(load)
                    elif outcome == "skip":
                        self.assertIsNone(self.check(load))
                    else:
                        self.assertEqual(
                            self.check(load).contents, self.ipa.read_bytes()
                        )
                    load.assert_called_once_with()

    def test_missing_attempt_fails_before_the_catalog_check(self):
        stamps = publication_stamps()
        del stamps["InstallerAttempt"]
        write_ipa(self.ipa, stamps)
        load = Mock(return_value=where_catalog(13))
        with self.assertRaisesRegex(ValueError, "InstallerAttempt"):
            self.check(load)
        load.assert_not_called()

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
