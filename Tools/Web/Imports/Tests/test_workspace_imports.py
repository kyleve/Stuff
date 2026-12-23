import unittest
from unittest.mock import patch

from Tools.Web.Imports.Sources.workspace_imports import workspace_imports


class WebImportsTests(unittest.TestCase):
    def test_extracts_import_syntax_without_executing_the_source(self):
        files = {
            "src/index.astro": """---
import page from '../../Other/src/page.ts';
throw Error('never execute');
---
<style>@import url(../../Theme/src/print.css);</style>
<script>import '../scripts/site.ts';</script>""",
            "src/loader.ts": "void import('../../Data/src/catalog.ts')",
            "src/print.css": """/* @import 'fake.css'; */
@import 'layout.css' screen;
.card { background: url("../../Other/src/image.png"); }""",
            "src/broken.css": "@import var(--theme);",
            "src/computed.ts": "void import('./' + name)",
            "src/glob.mjs": "import.meta.glob('../../Outside/*.ts')",
            "src/broken.ts": "import {",
            "src/exports.ts": "export * from '../../Other/src/data.ts';",
        }
        cache = {}
        imported = dict(workspace_imports(cache, files))
        self.assertEqual(
            imported,
            {
                "src/index.astro": [
                    "../../Other/src/page.ts",
                    "../../Theme/src/print.css",
                    "../scripts/site.ts",
                ],
                "src/loader.ts": ["../../Data/src/catalog.ts"],
                "src/print.css": ["../../Other/src/image.png", "layout.css"],
                "src/broken.css": None,
                "src/computed.ts": None,
                "src/glob.mjs": None,
                "src/broken.ts": None,
                "src/exports.ts": ["../../Other/src/data.ts"],
            },
        )
        with patch("subprocess.run") as parse:
            self.assertEqual(dict(workspace_imports(cache, files)), imported)
            parse.assert_not_called()
            parse.return_value.stdout = "[]"
            with self.assertRaisesRegex(ValueError, "Incomplete web"):
                dict(workspace_imports(cache, {"src/loader.ts": "import './new.ts'"}))
