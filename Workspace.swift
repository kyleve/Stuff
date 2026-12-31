import ProjectDescription
import ProjectDescriptionHelpers

private let hostsAndApps = [
    appTarget("Where"),
    appTarget("RegionViewer"),
    sharedTarget("StuffTestHost"),
    appTarget("BroadwayCatalog"),
]

private func ordinaryTestScheme(
    name: String,
    tests: [TargetReference],
    hosts: [TargetReference] = hostsAndApps,
) -> Scheme {
    .scheme(
        name: name,
        shared: true,
        buildAction: .buildAction(targets: hosts + tests),
        testAction: .targets(
            tests.map { .testableTarget(target: $0, parallelization: .disabled) },
        ),
    )
}

private func snapshotTestScheme(
    name: String,
    tests: [TargetReference],
    apps: [TargetReference] = [],
) -> Scheme {
    .scheme(
        name: name,
        shared: true,
        buildAction: .buildAction(targets: apps + tests),
        testAction: .targets(
            tests.map { .testableTarget(target: $0) },
            arguments: .arguments(environmentVariables: snapshotEnvironment),
        ),
    )
}

private func groupedTests(_ tests: [TargetReference]) -> [TargetReference] {
    [sharedTarget(groupedLibraryTargetName)] + tests
        .filter { !groupedLibraryTestNames.contains($0.targetName) }
}

private let snapshotTests = [
    sharedTarget("WhereUISnapshotTests"),
    sharedTarget("ToolsSnapshotTests"),
    sharedTarget("InstallerKitUISnapshotTests"),
    sharedTarget("FlyoverSnapshotTests"),
    sharedTarget("PeriscopeToolsSnapshotTests"),
    sharedTarget("InspectorSnapshotTests"),
]

private func validationSchemes() -> [Scheme] {
    let selection = Environment.iosSelection.getString(default: "")
    if !selection.isEmpty {
        let entries = selection.split(separator: ",", omittingEmptySubsequences: false)
            .map(String.init)
        let ids = Set(entries)
        let apps = hostsAndApps.filter { ids.contains($0.validationID) }
        let units = ordinaryTests.filter { ids.contains($0.validationID) }
        let images = snapshotTests.filter { ids.contains($0.validationID) }
        precondition(
            ids.count == entries.count && ids.count == apps.count + units.count + images.count,
            "Duplicate or unknown iOS target",
        )
        precondition(!apps.isEmpty, "Missing iOS app or test host")
        if units.isEmpty, images.isEmpty {
            return [.scheme(
                name: "Stuff-iOS-Apps",
                shared: true,
                buildAction: .buildAction(targets: apps),
            )]
        }
        var schemes: [Scheme] = []
        if !units.isEmpty {
            let grouped = units.contains { groupedLibraryTestNames.contains($0.targetName) }
            schemes.append(ordinaryTestScheme(
                name: grouped ? "Stuff-iOS-FullTests" : "Stuff-iOS-Tests",
                tests: grouped ? groupedTests(units) : units,
                hosts: apps,
            ))
        }
        if !images.isEmpty {
            schemes.append(snapshotTestScheme(
                name: "StuffSnapshotTests",
                tests: images,
                apps: units.isEmpty ? apps : [],
            ))
        }
        return schemes
    }
    return [
        ordinaryTestScheme(name: "Stuff-iOS-Tests", tests: ordinaryTests),
        ordinaryTestScheme(name: "Stuff-iOS-FullTests", tests: groupedTests(ordinaryTests)),
        snapshotTestScheme(name: "StuffSnapshotTests", tests: snapshotTests),
    ] + snapshotTests.map { test in
        // Test filters narrow execution only. Recording must also skip unrelated build steps.
        snapshotTestScheme(name: "Flyover-\(test.targetName)", tests: [test])
    }
}

/// Tuist generates the package project at the repository root. The workspace
/// combines it with the apps and shared test host, each in its own project.
let workspace = Workspace(
    name: "StuffApps",
    projects: [appProject, testProject],
    schemes: validationSchemes(),
)
