import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import publish


class PublicationTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.url = "https://mini.example.ts.net/mr-review-updates/"
        self.feed = self.root / "appcast.xml"
        self.archive = self.root / "MrReview-4.zip"
        self.archive.write_bytes(b"zip")
        self.feed.write_text(f"""<rss xmlns:sparkle="{publish.NS[1:-1]}"><channel><item>
            <sparkle:version>4</sparkle:version>
            <enclosure url="{self.url}MrReview-4.zip" length="3" sparkle:edSignature="test"/>
            </item></channel></rss>""")

    def test_requires_https_and_the_expected_download_path(self):
        self.assertEqual(publish.base_url(self.url.rstrip("/")), self.url)
        for value in [
            "http://mini/mr-review-updates/",
            self.url + "?token=x",
            "https://user:password@mini/mr-review-updates/",
            self.url + "../",
        ]:
            with self.assertRaises(ValueError):
                publish.base_url(value)

    @patch.object(publish, "verify")
    def test_preserves_the_existing_channel(self, verify):
        publish.check_previous(self.root, 5, self.url, self.root)
        verify.assert_called_once_with(self.feed, self.root)
        for number, url in [
            (3, self.url),
            (4, self.url),
            (5, self.url.replace("mini", "other")),
        ]:
            with self.assertRaises(ValueError):
                publish.check_previous(self.root, number, url, self.root)
        self.feed.unlink()
        with self.assertRaises(ValueError):
            publish.check_previous(self.root, 5, self.url, self.root)

    @patch.object(publish, "run")
    def test_checks_both_signatures_and_exact_download(self, run):
        publish.check_release(self.feed, self.archive, 4, self.url, self.root)
        self.assertEqual(
            [call.args[-1] for call in run.call_args_list], [self.feed, "test"]
        )
        self.archive.write_bytes(b"truncated")
        with self.assertRaises(ValueError):
            publish.check_release(self.feed, self.archive, 4, self.url, self.root)

    @patch.object(publish, "ensure_tools", return_value=Path("unused"))
    @patch.object(publish, "build")
    @patch.object(
        publish, "verify", side_effect=subprocess.CalledProcessError(1, "sign_update")
    )
    def test_bad_existing_signature_stops_before_build(self, verify, build, tools):
        previous = self.feed.read_bytes()
        with self.assertRaises(subprocess.CalledProcessError):
            publish.publish(self.root, 5, self.url, "Notes", "TEAM")
        build.assert_not_called()
        self.assertEqual(self.feed.read_bytes(), previous)
        self.assertFalse((self.root / "MrReview-5.zip").exists())

    def test_failed_feed_switch_preserves_old_release_and_allows_retry(self):
        previous = self.feed.read_bytes()
        stage = self.root / "stage"
        stage.mkdir()
        archive = stage / "MrReview-5.zip"
        archive.write_bytes(b"new")
        feed = stage / "appcast.xml"
        with self.assertRaises(FileNotFoundError):
            publish.activate(self.root, archive, feed)
        self.assertEqual(self.feed.read_bytes(), previous)
        self.assertFalse((self.root / archive.name).exists())
        feed.write_bytes(b"new feed")
        publish.activate(self.root, archive, feed)
        self.assertEqual(self.feed.read_bytes(), b"new feed")
        self.assertEqual((self.root / archive.name).read_bytes(), b"new")
        self.assertEqual(self.archive.read_bytes(), b"zip")
