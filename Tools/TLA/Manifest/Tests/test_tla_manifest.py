import json
from pathlib import Path
import tempfile
import unittest

from Tools.TLA.Manifest.Sources import tla_manifest


class TlaCheckTests(unittest.TestCase):
    def test_rejects_duplicate_cases_unknown_expectations_and_sources(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            path = root / "manifest.json"
            path.write_text(
                json.dumps(
                    {
                        "source": "pluscal",
                        "module": "Example.tla",
                        "cases": [
                            {"name": "same", "config": "A.cfg", "expect": "pass"},
                            {"name": "same", "config": "B.cfg", "expect": "pass"},
                        ],
                    }
                )
            )
            with self.assertRaisesRegex(
                tla_manifest.TlaCheckError, "duplicate case name"
            ):
                tla_manifest.load_manifest(path)

            path.write_text(
                json.dumps(
                    {
                        "source": "pluscal",
                        "module": "Example.tla",
                        "cases": [
                            {"name": "one", "config": "A.cfg", "expect": "maybe"}
                        ],
                    }
                )
            )
            with self.assertRaisesRegex(
                tla_manifest.TlaCheckError, "unknown expect 'maybe'"
            ):
                tla_manifest.load_manifest(path)

            path.write_text(
                json.dumps(
                    {
                        "source": "other",
                        "module": "Example.tla",
                        "cases": [{"name": "one", "config": "A.cfg", "expect": "pass"}],
                    }
                )
            )
            with self.assertRaisesRegex(tla_manifest.TlaCheckError, "pluscal.*tla"):
                tla_manifest.load_manifest(path)

    def test_rejects_truncated_manifest_json(self):
        with tempfile.TemporaryDirectory() as temporary:
            path = Path(temporary) / "manifest.json"
            path.write_text('{"source": "tla",')

            with self.assertRaisesRegex(tla_manifest.TlaCheckError, "could not read"):
                tla_manifest.load_manifest(path)
