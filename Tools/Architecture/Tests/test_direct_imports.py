"""Check project parsing and shared source ownership."""

from pathlib import Path
import shutil
import tempfile
import unittest

from Tools.Architecture.direct_imports import missing_dependencies
from Tools.repository import repository_root
from Tools.Testing.test_targets import direct_dependencies


class UnitTestTargetTests(unittest.TestCase):
    def test_import_check_follows_linked_products_independently_of_scripts(self):
        root = repository_root(__file__)
        project = (root / "Tests/Project.swift").read_text()
        package = {"products": [], "targets": []}
        links = direct_dependencies(package, project)
        self.assertIn("CreditKit", links["target:CreditKitTests"])
        changed = project.replace("scripts: scripts,", "scripts: scripts + [],")
        self.assertEqual(direct_dependencies(package, changed), links)
        edge = ".external(name: productDependency),"
        for replacement in ("", edge * 2):
            with (
                self.subTest(replacement=replacement),
                self.assertRaisesRegex(ValueError, "productDependency"),
            ):
                direct_dependencies(package, project.replace(edge, replacement))


@unittest.skipUnless(shutil.which("xcrun"), "requires Xcode's SwiftSyntax")
class DirectImportTests(unittest.TestCase):
    def test_shared_source_needs_a_direct_dependency_in_each_owner(self):
        package = {
            "products": [
                {"name": "PublicCore", "targets": ["Core"]},
                {"name": "UI", "targets": ["UI"]},
            ],
            "targets": [
                {"name": "Core"},
                {"name": "UI", "dependencies": [{"target": ["Core"]}]},
            ],
        }
        project = """
func unitTests() -> Target {
    var dependencies: [TargetDependency] = [
        .external(name: productDependency),
        .target(name: "Host"),
    ]
    for product in extraPackageProducts {
        dependencies.append(.external(name: product))
    }
    return .target(name: name, dependencies: dependencies)
}
unitTests(name: "UITests", productDependency: "UI", sources: .paths(["//Shared/UI/Tests/**"]))
unitTests(name: "UISnapshotTests", productDependency: "UI", sources: .paths(["//Shared/UI/Tests/Support/TestStore.swift"]))
"""
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            source = root / "Shared/UI/Tests/Support/TestStore.swift"
            source.parent.mkdir(parents=True)
            source.write_text(
                "#if DEBUG\n@testable import Core\n#endif\n"
                'import Foundation\nlet example = "import Host"\n'
            )
            explicit = 'extraPackageProducts: ["PublicCore"],'
            project = project.replace(
                'name: "UITests",', f'name: "UITests", {explicit}'
            )
            self.assertEqual(
                missing_dependencies(root, package, [], [project]),
                [
                    "Shared/UI/Tests/Support/TestStore.swift: UISnapshotTests must declare Core"
                ],
            )
            project = project.replace(
                'name: "UISnapshotTests",', f'name: "UISnapshotTests", {explicit}'
            )
            self.assertEqual(missing_dependencies(root, package, [], [project]), [])
