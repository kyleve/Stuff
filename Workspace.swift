import ProjectDescription
import ProjectDescriptionHelpers

private let hostsAndApps = [
    appTarget("Where"),
    appTarget("MrReview"),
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

private func snapshotTestScheme(name: String, tests: [TargetReference]) -> Scheme {
    .scheme(
        name: name,
        shared: true,
        buildAction: .buildAction(targets: tests),
        testAction: .targets(
            tests.map { .testableTarget(target: $0) },
            arguments: .arguments(environmentVariables: snapshotEnvironment),
        ),
    )
}

private let fullTests = [sharedTarget(groupedLibraryTargetName)] + ordinaryTests
    .filter { !groupedLibraryTestNames.contains($0.targetName) }

private let snapshotTests = [
    sharedTarget("MrReviewUISnapshotTests"),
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
        snapshotTestScheme(name: "StuffSnapshotTests", tests: snapshotTests),
        ordinaryTestScheme(
            name: "MrReview-iOS-Tests",
            tests: ordinaryTests.filter { $0.targetName.hasPrefix("MrReview") },
            hosts: [appTarget("MrReview"), sharedTarget("StuffTestHost")],
        ),
        snapshotTestScheme(
            name: "MrReviewSnapshotTests",
            tests: snapshotTests.filter { $0.targetName.hasPrefix("MrReview") },
        ),
    ],
)
