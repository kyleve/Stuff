import ProjectDescription

public let appProject: Path = "//Apps"
public let testProject: Path = "//Tests"

public func appTarget(_ name: String) -> TargetReference {
    .project(path: appProject, target: name)
}

public func sharedTarget(_ name: String) -> TargetReference {
    .project(path: testProject, target: name)
}

/// Keep the built-products override for SwiftPM resource accessors in test products.
/// The native frameworks resolve their resources from the embedded framework bundle.
public let packageResourceEnvironment: [String: EnvironmentVariable] = [
    "PACKAGE_RESOURCE_BUNDLE_PATH": "$(BUILT_PRODUCTS_DIR)",
]

/// Xcode can run a single target or the workspace scheme. Pin both so local dates,
/// screen scale and runtime match the recorded images in either entry point.
public let snapshotEnvironment: [String: EnvironmentVariable] =
    packageResourceEnvironment.merging([
        "SNAPSHOT_EXPECTED_SIMULATOR_RUNTIME_VERSION": "27.2",
        "SNAPSHOT_EXPECTED_SCREEN_SCALE": "3",
        "SNAPSHOT_EXPECTED_TIMEZONE": "America/Los_Angeles",
        "TZ": "America/Los_Angeles",
    ]) { _, new in new }

public let groupedLibraryTestNames: Set<String> = [
    "BroadwayCoreTests",
    "BroadwayUITests",
    "CreditKitTests",
    "FlyoverTests",
    "InspectorTests",
    "InstallerKitTests",
    "InstallerKitUITests",
    "JournalKitTests",
    "PeriscopeCoreTests",
    "RegionKitTests",
    "SnapshotKitTests",
    "WhereCrashReportingTests",
]

public let groupedLibraryTargetName = "GroupedLibraryTests"

public let ordinaryTests: [TargetReference] = [
    sharedTarget("CreditKitTests"),
    sharedTarget("WhereCrashReportingTests"),
    sharedTarget("LifecycleKitTests"),
    sharedTarget("LifecycleKitUITests"),
    sharedTarget("JournalKitTests"),
    sharedTarget("PeriscopeCoreTests"),
    sharedTarget("PeriscopeUITests"),
    sharedTarget("PeriscopeToolsTests"),
    sharedTarget("InspectorTests"),
    sharedTarget("FlyoverTests"),
    sharedTarget("SnapshotKitTests"),
    sharedTarget("SnapshotKitTestingTests"),
    sharedTarget("RegionKitTests"),
    sharedTarget("InstallerKitTests"),
    sharedTarget("InstallerKitUITests"),
    sharedTarget("WhereCoreTests"),
    appTarget("WhereTests"),
    sharedTarget("WherePresentationTests"),
    sharedTarget("WhereWidgetUITests"),
    sharedTarget("WhereUITests"),
    sharedTarget("WhereIntentsTests"),
    sharedTarget("BroadwayCoreTests"),
    sharedTarget("BroadwayUITests"),
    appTarget("BroadwayCatalogTests"),
]

/// Tuist's generated schemes do not give every unit bundle a standalone test action.
/// Use the same membership for focused runs and the workspace-wide schemes.
public func individualTestSchemes(in project: Path) -> [Scheme] {
    ordinaryTests.filter { $0.projectPath == project }.map { test in
        .scheme(
            name: test.targetName,
            shared: true,
            buildAction: .buildAction(targets: [.target(test.targetName)]),
            testAction: .targets(
                [.testableTarget(target: .target(test.targetName))],
                arguments: .arguments(environmentVariables: packageResourceEnvironment),
            ),
        )
    }
}
