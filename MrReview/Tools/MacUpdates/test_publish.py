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

    @patch.object(publish, "run")
    def test_publisher_optimizes_debug_and_generates_symbols(self, run):
        app = publish.build("TEAM")
        args = run.call_args.args
        self.assertEqual(args[args.index("-configuration") + 1], "Debug")
        self.assertEqual(app.parent.name, "Debug-maccatalyst")
        for setting in (
            "DEVELOPMENT_TEAM=TEAM",
            "SWIFT_OPTIMIZATION_LEVEL=-O",
            "GCC_OPTIMIZATION_LEVEL=s",
            "DEBUG_INFORMATION_FORMAT=dwarf-with-dsym",
            "ENABLE_DEBUG_DYLIB=NO",
        ):
            self.assertIn(setting, args)

    @patch.object(publish, "output")
    def test_only_matching_app_and_plugin_symbols_survive_outside_downloads(
        self, output
    ):
        products = self.root / "Build Products"
        app = self.root / "stage/MrReview.app"
        first = "a6d60633-8f6c-436f-b5f7-e5df0a129abe"
        second = "69f49f9a-e0c6-4816-996e-2242df2f4828"
        plugin = "60c11ae7-ad43-40bc-afda-f5dd8b9f706e"
        app_symbols = products / "Debug-maccatalyst/MrReview.app.dSYM"
        plugin_symbols = products / "Debug/MrReviewUpdates.bundle.dSYM"
        for symbols in (app_symbols, plugin_symbols):
            symbols.mkdir(parents=True)
        (app_symbols / "uuid").write_text(first)
        (plugin_symbols / "uuid").write_text(plugin)
        current = second

        def dump(tool, command, flag, image):
            self.assertEqual((tool, command, flag), ("xcrun", "dwarfdump", "--uuid"))
            if image.suffix == ".dSYM":
                identity = (image / "uuid").read_text()
            else:
                identity = {"MrReview": current, "MrReviewUpdates": plugin}[image.name]
            return f"UUID: {identity.upper()} (arm64) {image}\n".encode()

        output.side_effect = dump
        with patch.object(publish, "HOME", self.root):
            with self.assertRaisesRegex(ValueError, "Wrong symbols"):
                publish.keep_symbols(app, products, 5)
            saved = self.root / "Symbols/5"
            self.assertFalse((saved / second / app_symbols.name).exists())
            current = first
            publish.keep_symbols(app, products, 5)
            current = second
            (app_symbols / "uuid").write_text(second)
            publish.keep_symbols(app, products, 5)
            for identity, bundle in (
                (first, app_symbols),
                (second, app_symbols),
                (plugin, plugin_symbols),
            ):
                self.assertEqual(
                    (saved / identity / bundle.name / "uuid").read_text(), identity
                )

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
