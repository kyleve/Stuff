import unittest
from unittest.mock import patch

from Tools.Web.Imports.Sources.workspace_imports import workspace_imports


class WebImportsTests(unittest.TestCase):
    def test_filesystem_inputs_follow_the_workspace_or_the_importer(self):
        cases = {
            "src/app.mts": "readFileSync('notes.md')",
            "tests/download.ts": "await download.createReadStream()",
            "src/view.tsx": "import data from '/notes.md?raw'; const a = <span />",
            "src/alias.ts": "import { readFileSync as read } from 'node:fs'; read('prefix' + part)",
            "src/item.ts": "fs.readFile(new URL('../doc.txt', import.meta.url))",
            "src/data.ts": "const path = process.env.INPUT; readFileSync(path)",
        }
        imports, gaps = workspace_imports({}, cases)
        self.assertEqual(gaps, {"src/alias.ts"})
        self.assertEqual(
            imports,
            {
                "src/app.mts": ["/notes.md"],
                "tests/download.ts": [],
                "src/view.tsx": ["/notes.md?raw"],
                "src/alias.ts": ["node:fs"],
                "src/item.ts": ["../doc.txt"],
                "src/data.ts": ["env:INPUT"],
            },
        )

    def test_astro_expressions_and_external_scripts_are_read_even_outside_frontmatter(
        self,
    ):
        source = """<p>{(await import('../../Other/src/data.ts')).value}</p>
<script src="../../Other/src/widget.ts"></script>"""
        self.assertEqual(
            workspace_imports({}, {"page.astro": source}),
            (
                {
                    "page.astro": [
                        "../../Other/src/data.ts",
                        "../../Other/src/widget.ts",
                    ]
                },
                set(),
            ),
        )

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
        imported, gaps = workspace_imports(cache, files)
        self.assertEqual(
            gaps, {"src/broken.css", "src/computed.ts", "src/glob.mjs", "src/broken.ts"}
        )
        self.assertEqual(
            imported,
            {
                "src/index.astro": [
                    "../../Other/src/page.ts",
                    "../../Theme/src/print.css",
                    "../scripts/site.ts",
                ],
                "src/loader.ts": ["../../Data/src/catalog.ts"],
                "src/print.css": ["../../Other/src/image.png", "./layout.css"],
                "src/broken.css": [],
                "src/computed.ts": [],
                "src/glob.mjs": [],
                "src/broken.ts": [],
                "src/exports.ts": ["../../Other/src/data.ts"],
            },
        )
        with patch("subprocess.run") as parse:
            self.assertEqual(workspace_imports(cache, files), (imported, gaps))
            parse.assert_not_called()
            parse.return_value.stdout = "[]"
            with self.assertRaisesRegex(ValueError, "Incomplete web"):
                workspace_imports(cache, {"src/loader.ts": "import './new.ts'"})
