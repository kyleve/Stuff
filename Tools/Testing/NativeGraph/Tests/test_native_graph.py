"""Read native product membership and validate attribution inputs."""

import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from Tools.Tests.Support.git_repository import GitRepository
from Tools.InstallerKit.Sources import installer_dependencies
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

    def test_one_trusted_graph_serves_every_archive_and_both_comparisons(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        root = Path(temporary.name)
        repo = GitRepository(root)
        apps = [
            {
                "id": name.lower(),
                "name": name,
                "bundleIdentifier": f"com.stuff.{name.lower()}",
                "signing": {
                    "host": {
                        "name": name,
                        "environment_key": f"TUIST_{name.upper()}_PROFILE",
                    }
                },
            }
            for name in ("Fourth", "MrReview")
        ]
        self.package["dependencies"] = []
        repo.write(".github/installer-apps.json", json.dumps(apps))
        repo.write("Package.swift", "// trusted checkout")
        repo.write("Tests/Project.swift", self.tests)
        repo.write("Apps/Project.swift", APP)
        repo.write(CONFIG, json.dumps({"output": OUTPUT}))
        repo.write(STAMP, "#!/bin/bash")
        (root / STAMP).chmod(0o755)
        previous = repo.commit()
        with patch.object(
            installer_dependencies, "read_package", return_value=self.package
        ):
            for path, skipped in (
                (STAMP, {"mrreview"}),
                (CONFIG, {"mrreview"}),
                ("Apple/Apps/Fourth/Viewer/Sources/Tool.swift", {"mrreview", "fourth"}),
                ("Shared/Core/Sources/Core.swift", set()),
                ("Apple/Apps/Fourth/App/Scripts/new.sh", set()),
            ):
                with self.subTest(path=path):
                    if path == CONFIG:
                        repo.write(path, json.dumps({"output": OUTPUT, "sources": []}))
                    else:
                        repo.write(path, "new")
                    head = repo.commit()
                    archives = installer_dependencies.ArchiveDependencies(root, head)
                    self.assertEqual(
                        skipped,
                        {
                            app["id"]
                            for app in apps
                            if archives.unaffected(app["id"], previous, previous)
                        },
                    )
                    previous = head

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
