"""Tuist accepts transitive imports through external packages, including ours."""

import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

from Tools.repository import repository_root

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from test_selection import (
    Graph,
    declarations,
    read_package,
    read_projects,
    target_sources,
)
from Tools.Tests.test_test_selection import manifests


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
    graph = Graph.read(package, *projects)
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

    # Expand local products once to their exported targets. Following target
    # dependencies here would silently allow transitive imports again.
    def modules(dependency):
        if dependency.startswith("product:") and dependency in graph.dependencies:
            return {node.split(":")[1] for node in graph.dependencies[dependency]}
        return {dependency.split(":")[1]}

    direct = {
        node: set().union(*(modules(dep) for dep in graph.dependencies[node]))
        for node in graph.roots
    }
    known = {node.split(":")[1] for node in graph.roots}.union(*direct.values())

    errors = []
    for path, imports in swift_imports(owners).items():
        for node in owners[path]:
            name = node.split(":")[1]
            for module in known.intersection(imports) - direct[node] - {name}:
                errors.append(
                    f"{Path(path).relative_to(root)}: {name} must declare {module}"
                )
    return sorted(errors)


@unittest.skipUnless(shutil.which("xcrun"), "requires Xcode's SwiftSyntax")
class DirectImportTests(unittest.TestCase):
    def test_repository_declares_imports(self):
        root = repository_root(__file__)
        package_sources = json.loads(
            subprocess.check_output(
                ["swift", "package", "describe", "--type", "json"], cwd=root
            )
        )["targets"]
        errors = missing_dependencies(
            root, read_package(root), package_sources, read_projects(root)
        )
        self.assertFalse(errors, "\n".join(errors))

    def test_shared_source_needs_a_direct_dependency_in_each_owner(self):
        package, project = manifests()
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
