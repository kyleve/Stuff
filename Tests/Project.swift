import ProjectDescription
import ProjectDescriptionHelpers

private let installerSiteFixtureScript: String = if Environment.prebuiltInstallerSiteFixture
    .getString(default: "") == "1"
{
    """
    cp "$STUFF_ROOT/.build/installer-site-fixture/InstallerSiteSnapshots.json" \\
        "$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/InstallerSiteSnapshots.json"
    """
} else {
    """
    cd "$STUFF_ROOT"
    PYTHONDONTWRITEBYTECODE=1 python3 -m Tools.Tests.Fixtures.installer_update_site_snapshots \\
        --output "$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH/InstallerSiteSnapshots.json"
    """
}

/// AccessibilitySnapshot enables simulator accessibility from an Objective-C
/// +load method. Preserve it when the parser is linked from a static framework.
private let hostedTestSettings: Settings = .settings(base: ["OTHER_LDFLAGS": "$(inherited) -ObjC"])

func unitTests(
    name: String,
    bundleIdSuffix: String,
    productDependency: String,
    sources: ProjectDescription.SourceFilesList,
    resources: ResourceFileElements = [],
    extraPackageProducts: [String] = [],
    environmentVariables: [String: EnvironmentVariable] = [:],
    scripts: [TargetScript] = [],
) -> Target {
    var dependencies: [TargetDependency] = [
        .external(name: productDependency),
        .external(name: "TestHostSupport"),
        .target(name: "StuffTestHost"),
    ]
    for product in extraPackageProducts {
        dependencies.append(.external(name: product))
    }
    return .target(
        name: name,
        destinations: destinations,
        product: .unitTests,
        bundleId: "com.stuff.\(bundleIdSuffix).tests",
        deploymentTargets: deployment,
        sources: sources,
        resources: resources,
        scripts: scripts,
        dependencies: dependencies,
        settings: hostedTestSettings,
        environmentVariables: environmentVariables,
    )
}

/// Full runs compile these modules' existing tests into one hosted bundle.
/// Their individual targets continue to own the sources, resources and links for focused runs.
private func addingGroupedLibraryTests(to targets: [Target]) -> [Target] {
    let members = targets.filter { groupedLibraryTestNames.contains($0.name) }
    precondition(
        Set(members.map(\.name)) == groupedLibraryTestNames,
        "Unknown grouped library test target",
    )
    precondition(
        members.allSatisfy { $0.scripts.isEmpty && $0.environmentVariables.isEmpty },
        "Grouped library tests cannot have per-target build scripts or environment variables",
    )
    var linked = Set<TargetDependency>()
    let group = Target.target(
        name: groupedLibraryTargetName,
        destinations: destinations,
        product: .unitTests,
        bundleId: "com.stuff.groupedlibrary.tests",
        deploymentTargets: deployment,
        sources: .init(globs: members.flatMap { $0.sources?.globs ?? [] }),
        resources: .resources(members.flatMap { $0.resources?.resources ?? [] }),
        dependencies: members.flatMap(\.dependencies).filter { linked.insert($0).inserted },
        settings: hostedTestSettings,
    )
    return targets + [group]
}

let project = Project(
    name: "StuffTests",
    options: projectOptions,
    settings: projectSettings,
    targets: addingGroupedLibraryTests(to: [
        .target(
            name: "StuffTestHost",
            destinations: destinations,
            product: .app,
            bundleId: "com.stuff.stufftesthost",
            deploymentTargets: deployment,
            infoPlist: .extendingDefault(with: [
                "UILaunchScreen": .dictionary([:]),
                "UIApplicationSceneManifest": .dictionary([
                    "UIApplicationSupportsMultipleScenes": .boolean(false),
                    "UISceneConfigurations": .dictionary([
                        "UIWindowSceneSessionRoleApplication": .array([
                            .dictionary([
                                "UISceneConfigurationName": .string("Default Configuration"),
                                "UISceneDelegateClassName": .string(
                                    "$(PRODUCT_MODULE_NAME).SceneDelegate",
                                ),
                            ]),
                        ]),
                    ]),
                ]),
            ]),
            sources: .paths(["//Apple/Shared/StuffTestHost/Sources/**"]),
            // Resource-bearing packages belong to their test bundles.
            dependencies: [
                // Lets `SceneDelegate` stamp its window with `isMainTestHostWindow`
                // so hosted tests can find it via `TestHostSupport.hostKeyWindow()`.
                .external(name: "TestHostSupport"),
            ],
        ),
        unitTests(
            name: "MrReviewCoreTests",
            bundleIdSuffix: "mrreviewcore",
            productDependency: "MrReviewCore",
            sources: .paths(["//Apple/Apps/MrReview/MrReviewCore/Tests/**"]),
            extraPackageProducts: ["MrReviewAPI"],
        ),
        unitTests(
            name: "MrReviewUITests",
            bundleIdSuffix: "mrreviewui",
            productDependency: "MrReviewUI",
            sources: .paths(["//Apple/Apps/MrReview/MrReviewUI/Tests/**"]),
            extraPackageProducts: [
                "MrReviewAPI",
                "MrReviewCore",
                "BroadwayCore",
                "BroadwayUI",
                "AccessibilitySnapshotParser",
            ],
        ),
        unitTests(
            name: "MrReviewUISnapshotTests",
            bundleIdSuffix: "mrreviewui.snapshot",
            productDependency: "MrReviewUI",
            sources: .paths(["//Apple/Apps/MrReview/MrReviewUI/SnapshotTests/**"]),
            resources: [.glob(pattern: "//Apple/Apps/MrReview/Tools/Tests/ReviewShapes.json")],
            extraPackageProducts: [
                "MrReviewAPI",
                "MrReviewCore",
                "SnapshotKit",
                "SnapshotKitTesting",
            ],
            environmentVariables: snapshotEnvironment,
        ),
        unitTests(
            name: "CreditKitTests",
            bundleIdSuffix: "creditkit",
            productDependency: "CreditKit",
            sources: .paths(["//Apple/Shared/CreditKit/Tests/**"]),
        ),
        unitTests(
            name: "WhereCrashReportingTests",
            bundleIdSuffix: "wherecrashreporting",
            productDependency: "WhereCrashReporting",
            sources: .paths(["//Apple/Apps/Where/WhereCrashReporting/Tests/**"]),
        ),
        unitTests(
            name: "LifecycleKitTests",
            bundleIdSuffix: "lifecyclekit",
            productDependency: "LifecycleKit",
            sources: .paths(["//Apple/Shared/LifecycleKit/Tests/**"]),
        ),
        unitTests(
            name: "LifecycleKitUITests",
            bundleIdSuffix: "lifecyclekitui",
            productDependency: "LifecycleKitUI",
            sources: .paths(["//Apple/Shared/LifecycleKitUI/Tests/**"]),
            extraPackageProducts: ["AccessibilitySnapshotParser", "LifecycleKit"],
        ),
        unitTests(
            name: "JournalKitTests",
            bundleIdSuffix: "journalkit",
            productDependency: "JournalKit",
            sources: .paths(["//Apple/Shared/JournalKit/Tests/**"]),
        ),
        unitTests(
            name: "PeriscopeCoreTests",
            bundleIdSuffix: "periscopecore",
            productDependency: "PeriscopeCore",
            sources: .paths(["//Apple/Shared/Periscope/PeriscopeCore/Tests/**"]),
            extraPackageProducts: ["JournalKit"],
        ),
        unitTests(
            name: "PeriscopeUITests",
            bundleIdSuffix: "periscopeui",
            productDependency: "PeriscopeUI",
            sources: .paths(["//Apple/Shared/Periscope/PeriscopeUI/Tests/**"]),
            extraPackageProducts: ["PeriscopeCore"],
        ),
        unitTests(
            name: "PeriscopeToolsTests",
            bundleIdSuffix: "periscopetools",
            productDependency: "PeriscopeTools",
            sources: .paths(["//Apple/Shared/Periscope/PeriscopeTools/Tests/**"]),
            extraPackageProducts: [
                "AccessibilitySnapshotParser",
                "BroadwayCore",
                "BroadwayUI",
                "PeriscopeCore",
                "PeriscopeUI",
            ],
        ),
        unitTests(
            name: "InspectorTests",
            bundleIdSuffix: "inspector",
            productDependency: "Inspector",
            sources: .paths(["//Apple/Shared/Inspector/Tests/**"]),
            extraPackageProducts: ["AccessibilitySnapshotParser"],
        ),
        unitTests(
            name: "FlyoverTests",
            bundleIdSuffix: "flyover",
            productDependency: "Flyover",
            sources: .paths(["//Apple/Shared/Flyover/Tests/**"]),
            resources: [.glob(pattern: "//Apple/Shared/Flyover/Tests/Fixtures/*.json")],
            extraPackageProducts: ["BroadwayCore", "SnapshotKit"],
        ),
        unitTests(
            name: "SnapshotKitTests",
            bundleIdSuffix: "snapshotkit",
            productDependency: "SnapshotKit",
            sources: .paths(["//Apple/Shared/SnapshotKit/Tests/**"]),
        ),
        // Pixel probes need the host window but no reference images, so they run
        // with the ordinary tests.
        unitTests(
            name: "SnapshotKitTestingTests",
            bundleIdSuffix: "snapshotkittesting",
            productDependency: "SnapshotKitTesting",
            sources: .paths(["//Apple/Shared/SnapshotKitTesting/Tests/**"]),
            extraPackageProducts: ["SFSafeSymbols", "SnapshotKit"],
        ),
        unitTests(
            name: "RegionKitTests",
            bundleIdSuffix: "regionkit",
            productDependency: "RegionKit",
            sources: .paths(["//Apple/Apps/Where/RegionKit/Tests/**"]),
            extraPackageProducts: ["PeriscopeCore"],
        ),
        unitTests(
            name: "InstallerKitUITests",
            bundleIdSuffix: "installerkitui",
            productDependency: "InstallerKitUI",
            sources: .paths(["//Apple/Shared/InstallerKitUI/Tests/**"]),
            extraPackageProducts: ["BroadwayCore", "InstallerKit"],
        ),
        unitTests(
            name: "InstallerKitTests",
            bundleIdSuffix: "installerkit",
            productDependency: "InstallerKit",
            sources: .paths(["//Apple/Shared/InstallerKit/Tests/**"]),
        ),
        unitTests(
            name: "WhereCoreTests",
            bundleIdSuffix: "wherecore",
            productDependency: "WhereCore",
            sources: .paths(["//Apple/Apps/Where/WhereCore/Tests/**/*.swift"]),
            resources: [
                .folderReference(path: "//Apple/Apps/Where/WhereCore/Tests/Fixtures/Flights"),
            ],
            extraPackageProducts: ["InstallerKit", "PeriscopeCore", "RegionKit"],
        ),
        unitTests(
            name: "WherePresentationTests",
            bundleIdSuffix: "wherepresentation",
            productDependency: "WherePresentation",
            sources: .paths(["//Apple/Apps/Where/WherePresentation/Tests/**"]),
            extraPackageProducts: ["RegionKit", "SFSafeSymbols", "WhereCore"],
        ),
        unitTests(
            name: "WhereWidgetUITests",
            bundleIdSuffix: "wherewidgetui",
            productDependency: "WhereWidgetUI",
            sources: .paths(["//Apple/Apps/Where/WhereWidgetUI/Tests/**"]),
            extraPackageProducts: ["BroadwayUI", "RegionKit", "WhereCore", "WherePresentation"],
        ),
        unitTests(
            name: "WhereUITests",
            bundleIdSuffix: "whereui",
            productDependency: "WhereUI",
            sources: .paths(["//Apple/Apps/Where/WhereUI/Tests/**"]),
            // The parser initializes SwiftUI accessibility for hosted interaction tests,
            // including on fresh CI simulators with no accessibility tooling attached.
            extraPackageProducts: [
                "AccessibilitySnapshotParser",
                "BroadwayCore",
                "BroadwayUI",
                "CreditKit",
                "Flyover",
                "Inspector",
                "InstallerKit",
                "InstallerKitUI",
                "LifecycleKit",
                "PeriscopeCore",
                "PeriscopeTools",
                "RegionKit",
                "SnapshotKit",
                "WhereCore",
                "WherePresentation",
            ],
        ),
        unitTests(
            name: "WhereIntentsTests",
            bundleIdSuffix: "whereintents",
            productDependency: "WhereIntents",
            sources: .paths(["//Apple/Apps/Where/WhereIntents/Tests/**"]),
            extraPackageProducts: ["PeriscopeCore", "RegionKit", "WhereCore"],
        ),
        // Xcode runs each snapshot bundle in a separate host process. That keeps
        // SnapshotKitTesting’s lock and UIKit swizzle state local to one capture
        // pipeline. Recheck process isolation if the runner starts sharing hosts.
        unitTests(
            name: "WhereUISnapshotTests",
            bundleIdSuffix: "whereui.snapshot",
            productDependency: "WhereUI",
            sources: .paths([
                "//Apple/Apps/Where/WhereUI/SnapshotTests/**",
                "//Apple/Apps/Where/WhereUI/Tests/Support/AdaptivePaneLoadFixture.swift",
                "//Apple/Apps/Where/WhereUI/Tests/Support/SnapshotWorldFixture.swift",
                "//Apple/Apps/Where/WhereUI/Tests/Support/TestStore.swift",
            ]),
            extraPackageProducts: [
                "Flyover",
                "SnapshotKit",
                "SnapshotKitTesting",
                "WhereCore",
                "WhereWidgetUI",
            ],
            environmentVariables: snapshotEnvironment,
        ),
        unitTests(
            name: "InstallerKitUISnapshotTests",
            bundleIdSuffix: "installerkitui.snapshot",
            productDependency: "InstallerKitUI",
            sources: .paths(["//Apple/Shared/InstallerKitUI/SnapshotTests/**"]),
            extraPackageProducts: ["SnapshotKitTesting"],
            environmentVariables: snapshotEnvironment,
        ),
        unitTests(
            name: "ToolsSnapshotTests",
            bundleIdSuffix: "tools.snapshot",
            productDependency: "SnapshotKitTesting",
            sources: .paths(["//Tools/SnapshotTests/**"]),
            environmentVariables: snapshotEnvironment,
            scripts: [.post(
                script: installerSiteFixtureScript,
                name: "Prepare install-site snapshot fixtures",
                basedOnDependencyAnalysis: false,
            )],
        ),
        unitTests(
            name: "FlyoverSnapshotTests",
            bundleIdSuffix: "flyover.snapshot",
            productDependency: "Flyover",
            sources: .paths(["//Apple/Shared/Flyover/SnapshotTests/**"]),
            extraPackageProducts: ["SFSafeSymbols", "SnapshotKit", "SnapshotKitTesting"],
            environmentVariables: snapshotEnvironment,
        ),
        unitTests(
            name: "PeriscopeToolsSnapshotTests",
            bundleIdSuffix: "periscopetools.snapshot",
            productDependency: "PeriscopeTools",
            sources: .paths(["//Apple/Shared/Periscope/PeriscopeTools/SnapshotTests/**"]),
            extraPackageProducts: ["PeriscopeCore", "SnapshotKitTesting"],
            environmentVariables: snapshotEnvironment,
        ),
        unitTests(
            name: "InspectorSnapshotTests",
            bundleIdSuffix: "inspector.snapshot",
            productDependency: "Inspector",
            sources: .paths(["//Apple/Shared/Inspector/SnapshotTests/**"]),
            extraPackageProducts: ["SnapshotKitTesting"],
            environmentVariables: snapshotEnvironment,
        ),
        unitTests(
            name: "BroadwayCoreTests",
            bundleIdSuffix: "broadway.core",
            productDependency: "BroadwayCore",
            sources: .paths(["//Apple/Shared/Broadway/BroadwayCore/Tests/**"]),
        ),
        unitTests(
            name: "BroadwayUITests",
            bundleIdSuffix: "broadway.ui",
            productDependency: "BroadwayUI",
            sources: .paths(["//Apple/Shared/Broadway/BroadwayUI/Tests/**"]),
            extraPackageProducts: [
                "BroadwayCore",
            ],
        ),
    ]),
    schemes: individualTestSchemes(in: testProject),
)
