"""A Swift package and Tuist project with app, library and test targets."""

import json


def manifests():
    package = {
        "products": [{"name": "PublicCore", "targets": ["Core"]}],
        "targets": [
            {"name": "Core", "path": "Shared/Core/Sources", "dependencies": []},
            {
                "name": "UI",
                "path": "Shared/UI/Sources",
                "dependencies": [{"target": ["Core"]}],
            },
            {
                "name": "MacrosTests",
                "type": "test",
                "path": "Macros/Tests",
                "dependencies": [{"byName": ["Core"]}],
            },
        ],
    }
    package["products"].append({"name": "UI", "targets": ["UI"]})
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
let project = Project(
    targets: addingGroupedLibraryTests(to: [
        .target(
            name: "Host",
            product: .app,
            sources: .paths(["//Host/Sources/**"]),
            resources: [.glob(
                pattern: "//Host/Resources/**",
            )],
            dependencies: [.target(name: "Extension")],
        ),
        .target(
            name: "Extension",
            product: .appExtension,
            sources: .paths(["//Extension/Sources/**"]),
            dependencies: [],
        ),
"""
    for name, source, product, extra in [
        (
            "CoreTests",
            "Shared/Core/Tests/**/*.swift",
            "PublicCore",
            'resources: [.folderReference(path: "//Shared/Core/Tests/Fixtures")],',
        ),
        ("UITests", "Shared/UI/Tests/**", "UI", ""),
        ("UISnapshotTests", "Shared/UI/SnapshotTests/**", "UI", ""),
        ("ToolsSnapshotTests", "Tools/SnapshotTests/**", "External", ""),
    ] + [(f"Other{i}Tests", f"Other/{i}/Tests/**", "External", "") for i in range(11)]:
        sources = json.dumps("//" + source)
        if name == "UISnapshotTests":
            sources += ',\n                "//Shared/UI/Tests/Support/TestStore.swift"'
        project += f'''        unitTests(
            name: "{name}",
            productDependency: "{product}",
            sources: .paths([{sources}]),
            {extra}
        ),
'''
    return package, project + "    ]),\n)"
