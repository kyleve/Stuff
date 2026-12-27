import json
from pathlib import Path
import tempfile
import unittest

from Tools.Agents.metadata import declared_name
from Tools.Agents.skills import InvalidSkill, load_pins
from Tools.Agents.Tests.Support.checkout import write


class SkillsTests(unittest.TestCase):
    def test_paths_cannot_escape_replace_the_entry_or_hide_empty_components(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            for path in (
                "",
                "/a",
                "../a",
                "a/../b",
                "./a",
                "a//b",
                "a/",
                "a\\b",
                "a\0b",
            ):
                for change in ({"path": path}, {"exclude": [path]}):
                    with self.subTest(change=change), self.assertRaises(ValueError):
                        pin = {"repo": "a/b", "path": "ok", "ref": "123", **change}
                        write(
                            root / ".agents/external-skills.json",
                            json.dumps({"ok": pin}),
                        )
                        load_pins(root)

    def test_multiline_description_and_quoted_dates(self):
        for newline in ("\n", "\r\n"):
            header = newline.join(
                (
                    "---",
                    "name: abc-1",
                    "description: |",
                    "  Try it",
                    "  twice.",
                    "created: '2024-03-08'",
                    "---",
                )
            )
            self.assertEqual(declared_name(header), "abc-1")

    def test_rejects_malformed_fields_aliases_dates_and_unsupported_tags(self):
        for fields in (
            "[]",
            "name: example",
            "name: ../escape\ndescription: text",
            "name: example\ndescription: [",
            "name: example\ndescription: 42",
            "name: example\ndescription: '  '",
            "name: &n example\ndescription: *n",
            "name: example\ndescription: Test\nitems: [&id text, {nested: *id}]",
            "fields: &m {name: example, description: Test}\n<<: *m",
            "name: example\ndescription: Test\ncreated: 2024-03-08",
            "name: example\ndescription: Test\nobject: !other value",
            "name: example\ndescription: Test\nvalue: !!bool invalid",
            "name: example\ndescription: Test\nvalue: !!int ''",
        ):
            with self.subTest(fields=fields), self.assertRaises(InvalidSkill):
                declared_name(f"---\n{fields}\n---\n")
