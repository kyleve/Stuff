"""Read native product membership and validate attribution inputs."""

import json
from pathlib import Path
import tempfile
import unittest

from Tools.Tests.Support.git_repository import GitRepository
from Tools.Testing.NativeGraph.Sources.native_graph import (
    NativeGraph,
    attribution_configs,
    family_bundles,
)
from Tools.Tests.Support.native_manifests import APP, CONFIG, OUTPUT, STAMP, manifests


class NativeGraphTests(unittest.TestCase):
    def setUp(self):
        self.package, self.tests = manifests()
        self.graph = NativeGraph.read(self.package, self.tests, APP)

    def test_generated_inputs_belong_to_the_bundle_that_declares_the_script(self):
        tests = self.tests.replace(
            'name: "ToolsSnapshotTests",',
            'name: "ToolsSnapshotTests", scripts: [.post(script: "render", inputPaths: ["//Tools/render.py"])],',
        )
        graph = NativeGraph.read(self.package, tests, APP)
        bundle = graph.bundles["ToolsSnapshotTests"]
        self.assertEqual(graph.script_inputs[bundle], ["Tools/render.py"])
        self.assertEqual(graph.owners("Tools/render.py"), {bundle})
        self.assertNotIn(graph.bundles["UISnapshotTests"], graph.script_inputs)

    def test_family_membership_uses_literal_sources_not_names_or_resources(self):
        for family, expected in [
            ("Fourth", {"ReaderTests"}),
            ("MrReview", {"FourthUnrelatedTests"}),
            ("Absent", set()),
        ]:
            with self.subTest(family=family):
                self.assertEqual(expected, self.graph.family_bundles(family))
                self.assertEqual(expected, family_bundles(family, self.tests, APP))

    def test_computed_and_escaping_build_inputs_cannot_prove_skips(self):
        for replacement in ("computedPath", '"//../escape.sh"', '"local.sh"'):
            with self.subTest(replacement=replacement), self.assertRaises(ValueError):
                NativeGraph.read(
                    self.package, self.tests, APP.replace(f'"//{STAMP}"', replacement)
                )

    def test_attribution_must_stay_beside_its_config(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        repo = GitRepository(root)
        for output in (
            "Apple/Apps/Fourth/App/out.json",
            str(root / OUTPUT),
            "../out.json",
        ):
            repo.write(CONFIG, json.dumps({"output": output}))
            with self.subTest(output=output), self.assertRaises(ValueError):
                attribution_configs(root)
