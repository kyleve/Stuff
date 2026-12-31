"""Check which kind of reader can account for a native input."""

from contextlib import redirect_stderr
import io
import json
from types import SimpleNamespace
import unittest

from Tools.Architecture import ownership_rules as rules
from Tools.Architecture.ownership import unowned_inputs


class OwnershipTests(unittest.TestCase):
    def setUp(self):
        self.graph = SimpleNamespace(
            source_owners={}, resource_owners={}, missing_suites={}
        )

    def test_only_one_live_rule_on_one_file_can_be_excused(self):
        path = "Apple/Apps/Fruit/.installerkit/Example.swift"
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
        with redirect_stderr(io.StringIO()):
            self.assertTrue(rules.report([], allowed, staged=True))
            self.assertFalse(rules.report([], allowed, staged=False))
            for products in ({path}, set()):
                findings = unowned_inputs({path}, self.graph, products=products)
                self.assertEqual(
                    rules.report(findings, allowed, staged=False), bool(products)
                )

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
            "Apple/Feature/Tools/Tests/Fixtures/Icon.xcassets/Contents.json",
            "Apple/Feature/Tools/Tests/Fixtures/.installerkit/app.json",
            catalog,
            "Apple/Feature/Guide.png",
            "Apple/Feature/README.txt",
        }
        reference = "Apple/Fruit/SnapshotTests/__Snapshots__/CardTests/title.png"
        files.add(reference)
        self.graph.resource_owners = {
            path: {"App"} for path in (source, artwork, reference)
        }
        self.graph.missing_suites[reference] = (
            "Apple/Fruit/SnapshotTests/CardTests.swift"
        )
        errors = unowned_inputs(files, self.graph, products=set())
        self.assertCountEqual(
            [(path, rule) for path, rule, _ in errors],
            [
                (source, "unowned-source"),
                (artwork, "unregistered-input"),
                (config, "unowned-data"),
                (catalog, "unowned-data"),
                (reference, "missing-snapshot-suite"),
            ],
        )
        self.graph.source_owners[source] = {"App"}
        self.graph.resource_owners[catalog] = {"App"}
        self.graph.missing_suites.clear()
        self.assertFalse(
            list(unowned_inputs(files, self.graph, products={artwork, config}))
        )
