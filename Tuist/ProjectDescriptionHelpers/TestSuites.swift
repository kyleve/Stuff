import ProjectDescription

public let appProject: Path = "//Apps"
public let testProject: Path = "//Tests"

public func appTarget(_ name: String) -> TargetReference {
    .project(path: appProject, target: name)
}

public func sharedTarget(_ name: String) -> TargetReference {
    .project(path: testProject, target: name)
}

/// The package and the apps share a project name. CI uses checkout paths.
extension TargetReference {
    public var validationID: String {
        if projectPath == appProject {
            return "Apps/\(targetName)"
        }
        precondition(projectPath == testProject, "Unknown test project")
        return "Tests/\(targetName)"
    }
}

/// Xcode can run a single target or the workspace scheme. Pin both so local dates,
/// screen scale and runtime match the recorded images in either entry point.
public let snapshotEnvironment: [String: EnvironmentVariable] = [
    "SNAPSHOT_EXPECTED_SIMULATOR_RUNTIME_VERSION": "27.2",
    "SNAPSHOT_EXPECTED_SCREEN_SCALE": "3",
    "SNAPSHOT_EXPECTED_TIMEZONE": "America/Los_Angeles",
    "TZ": "America/Los_Angeles",
]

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
            testAction: .targets([.testableTarget(target: .target(test.targetName))]),
        )
    }
}
