import ProjectDescription
import ProjectDescriptionHelpers

private func ordinaryTestScheme(name: String, tests: [TargetReference]) -> Scheme {
    let hostsAndApps = [
        appTarget("Where"),
        appTarget("RegionViewer"),
        sharedTarget("StuffTestHost"),
        appTarget("BroadwayCatalog"),
    ]
    return .scheme(
        name: name,
        shared: true,
        buildAction: .buildAction(targets: hostsAndApps + tests),
        testAction: .targets(
            tests.map { .testableTarget(target: $0, parallelization: .disabled) },
            arguments: .arguments(environmentVariables: packageResourceEnvironment),
        ),
    )
}

private let fullTests = [sharedTarget(groupedLibraryTargetName)] + ordinaryTests
    .filter { !groupedLibraryTestNames.contains($0.targetName) }

private let snapshotTests = [
    sharedTarget("WhereUISnapshotTests"),
    sharedTarget("ToolsSnapshotTests"),
    sharedTarget("InstallerKitUISnapshotTests"),
    sharedTarget("FlyoverSnapshotTests"),
    sharedTarget("PeriscopeToolsSnapshotTests"),
    sharedTarget("InspectorSnapshotTests"),
]

/// Tuist generates the package project at the repository root. The workspace
/// combines it with the apps and shared test host, each in its own project.
let workspace = Workspace(
    name: "StuffApps",
    projects: [appProject, testProject],
    schemes: [
        ordinaryTestScheme(name: "Stuff-iOS-Tests", tests: ordinaryTests),
        ordinaryTestScheme(name: "Stuff-iOS-FullTests", tests: fullTests),
        .scheme(
            name: "StuffSnapshotTests",
            shared: true,
            buildAction: .buildAction(targets: snapshotTests),
            testAction: .targets(
                snapshotTests.map { .testableTarget(target: $0) },
                arguments: .arguments(environmentVariables: snapshotEnvironment),
            ),
        ),
    ],
)
