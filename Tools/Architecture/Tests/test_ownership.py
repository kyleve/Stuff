"""Check which kind of reader can account for a native input."""

import unittest

from Tools.Architecture.ownership import unowned_inputs


class OwnershipTests(unittest.TestCase):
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
