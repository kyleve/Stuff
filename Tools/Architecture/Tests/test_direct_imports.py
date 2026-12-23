"""Tuist accepts transitive imports through external packages, including ours."""

import json
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

from Tools.repository import repository_root

from Tools.Testing.test_targets import (
    direct_dependencies,
    declarations,
    read_projects,
    target_sources,
)


def swift_imports(paths):
    swift = Path(
        subprocess.check_output(["xcrun", "--find", "swift"], text=True).strip()
    )
    modules = swift.parents[1] / "lib/swift/host"
    scanner = Path(__file__).with_name("SwiftImports.swift")
    return json.loads(
        subprocess.check_output(
            [swift, "-I", modules, "-L", modules, scanner],
            input=json.dumps(sorted(paths)),
            text=True,
        )
    )


def missing_dependencies(root, package, package_sources, projects):
    direct = direct_dependencies(package, *projects)
    owners = {}
    # SwiftPM knows which files are sources, including target exclusions.
    for target in package_sources:
        for source in target["sources"]:
            if source.endswith(".swift"):
                path = root / target["path"] / source
                owners.setdefault(str(path), set()).add("package:" + target["name"])
    for project in projects:
        for name, declaration in declarations(project).items():
            for pattern in target_sources(declaration):
                if pattern.endswith("/**"):
                    pattern += "/*.swift"
                for path in root.glob(pattern):
                    if path.suffix == ".swift":
                        owners.setdefault(str(path), set()).add("target:" + name)

    known = {node.split(":")[1] for node in direct}.union(*direct.values())

    errors = []
    for path, imports in swift_imports(owners).items():
        for node in owners[path]:
            name = node.split(":")[1]
            for module in known.intersection(imports) - direct[node] - {name}:
                errors.append(
                    f"{Path(path).relative_to(root)}: {name} must declare {module}"
                )
    return sorted(errors)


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
    def test_repository_declares_imports(self):
        root = repository_root(__file__)
        package_sources = json.loads(
            subprocess.check_output(
                ["swift", "package", "describe", "--type", "json"], cwd=root
            )
        )["targets"]
        package = json.loads(
            subprocess.check_output(["swift", "package", "dump-package"], cwd=root)
        )
        errors = missing_dependencies(
            root, package, package_sources, read_projects(root)
        )
        self.assertFalse(errors, "\n".join(errors))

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
