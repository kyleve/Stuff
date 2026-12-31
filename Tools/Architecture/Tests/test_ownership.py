"""Check which kind of reader can account for a native input."""

from contextlib import redirect_stderr
import io
import json
import unittest

from Tools.Architecture import ownership_rules as rules
from Tools.Architecture.ownership import unowned_inputs


class OwnershipTests(unittest.TestCase):
    def test_only_one_live_rule_on_one_file_can_be_excused(self):
        path = "Apple/Fruit/Example.swift"
        entry = dict(
            path=path,
            rule="unowned-source",
            reason="Move fixture",
            issue="https://linear.app/kve/issue/STU-123",
        )

        def parse(*items):
            return rules.exceptions(json.dumps({"exceptions": items}).encode(), {path})

        for entries in (
            [entry, entry],
            [dict(entry, rule="unowned-data")],
            [dict(entry, path="Apple/Fruit/*")],
            [dict(entry, path="Apple/Fruit")],
            [dict(entry, path="Apple/Fruit/Missing.swift")],
            [dict(entry, reason=" ")],
            [dict(entry, issue="later")],
        ):
            with self.subTest(entries=entries), self.assertRaises(ValueError):
                parse(*entries)
        allowed = parse(entry)
        violation = (path, "unowned-source", "compile this file")
        with redirect_stderr(io.StringIO()):
            self.assertTrue(rules.report([], allowed, staged=True))
            self.assertFalse(rules.report([], allowed, staged=False))
            self.assertTrue(rules.report([violation], allowed, staged=False))
            other = (path, "unregistered-input", "register this file")
            self.assertFalse(rules.report([violation, other], allowed, staged=False))

    def test_a_resource_copy_cannot_own_a_source_or_register_an_app(self):
        source = "Apple/Feature/Tools/Example.swift"
        artwork = "Apple/Apps/Fruit/.installerkit/Icon.png"
        config = "Apple/Apps/Fruit/App/Resources/credits.json"
        data = "Apple/Feature/Tools/inputs.json"
        fixture = "Apple/Feature/Tools/Tests/Fixtures/Example.swift"
        catalog = "Apple/Feature/Sources/Tools/Localizable.xcstrings"
        files = {
            source,
            artwork,
            config,
            data,
            fixture,
            catalog,
            "Apple/Feature/Guide.png",
            "Apple/Feature/README.txt",
        }
        readers = {source, artwork}
        errors = unowned_inputs(files, sources=set(), readers=readers, products=set())
        self.assertCountEqual(
            [(path, rule) for path, rule, _ in errors],
            [
                (source, "unowned-source"),
                (artwork, "unregistered-input"),
                (config, "unowned-data"),
                (catalog, "unowned-data"),
            ],
        )
        self.assertFalse(
            list(
                unowned_inputs(
                    files,
                    sources={source},
                    readers=readers | {catalog},
                    products={artwork, config},
                )
            )
        )
