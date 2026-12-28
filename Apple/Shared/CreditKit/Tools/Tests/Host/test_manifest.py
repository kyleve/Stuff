"""Exercise actual SwiftPM evaluation without resolving or downloading packages."""

import json
from pathlib import Path
import tempfile
import unittest

from Apple.Shared.CreditKit.Tools.attribution import check_report


class ManifestTests(unittest.TestCase):
    def test_shipping_follows_target_links_but_stops_at_the_macro(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        manifest = root / "Package.swift"
        fixture = Path(__file__).resolve().parents[1] / "Fixtures/MacroPackage.swift"
        source = fixture.read_text()
        manifest.write_text(source)
        (root / "config.json").write_text(
            json.dumps(
                {
                    "sources": [
                        {
                            "type": "swiftPackageManager",
                            "manifest": manifest.name,
                            "shippedFrom": ["Shipping"],
                            "resolved": "Package.resolved",
                        }
                    ],
                    "output": "credits.json",
                }
            )
        )
        pins, rows = [], []
        for name, kind in (
            ("fake-runtime", "library"),
            ("fake-syntax", "developmentTool"),
            ("test-support", "developmentTool"),
        ):
            repo = f"https://github.com/example/{name}"
            pins.append(
                {"identity": name, "location": repo, "state": {"revision": "a" * 40}}
            )
            rows.append(
                {
                    "name": name,
                    "kind": kind,
                    "homepageURL": repo,
                    "version": "a" * 12,
                    "license": {"name": "MIT", "text": "notice"},
                }
            )
        (root / "Package.resolved").write_text(json.dumps({"pins": pins}))
        (root / "credits.json").write_text(json.dumps({"credits": rows}))
        check_report(root, "config.json")

        link = '.product(name: "FakeRuntime", package: runtime)'
        manifest.write_text(source.replace(link, "// " + link))
        with self.assertRaisesRegex(ValueError, "stale"):
            check_report(root, "config.json")
        self.assertFalse((root / ".build").exists())
