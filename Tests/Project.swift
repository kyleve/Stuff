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
        environmentVariables: packageResourceEnvironment
            .merging(environmentVariables) { _, new in new },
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
        members
            .allSatisfy {
                $0.scripts.isEmpty && $0.environmentVariables == packageResourceEnvironment
            },
        "Grouped library tests must share the test host environment and have no per-target build scripts",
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
        environmentVariables: packageResourceEnvironment,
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
            sources: .paths(["//Shared/StuffTestHost/Sources/**"]),
            // Resource-bearing packages belong to their test bundles.
            dependencies: [
                // Lets `SceneDelegate` stamp its window with `isMainTestHostWindow`
                // so hosted tests can find it via `TestHostSupport.hostKeyWindow()`.
                .external(name: "TestHostSupport"),
            ],
        ),
        unitTests(
            name: "CreditKitTests",
            bundleIdSuffix: "creditkit",
            productDependency: "CreditKit",
            sources: .paths(["//Shared/CreditKit/Tests/**"]),
        ),
        unitTests(
            name: "WhereCrashReportingTests",
            bundleIdSuffix: "wherecrashreporting",
            productDependency: "WhereCrashReporting",
            sources: .paths(["//Where/WhereCrashReporting/Tests/**"]),
        ),
        unitTests(
            name: "LifecycleKitTests",
            bundleIdSuffix: "lifecyclekit",
            productDependency: "LifecycleKit",
            sources: .paths(["//Shared/LifecycleKit/Tests/**"]),
        ),
        unitTests(
            name: "LifecycleKitUITests",
            bundleIdSuffix: "lifecyclekitui",
            productDependency: "LifecycleKitUI",
            sources: .paths(["//Shared/LifecycleKitUI/Tests/**"]),
            extraPackageProducts: ["AccessibilitySnapshotParser", "LifecycleKit"],
        ),
        unitTests(
            name: "JournalKitTests",
            bundleIdSuffix: "journalkit",
            productDependency: "JournalKit",
            sources: .paths(["//Shared/JournalKit/Tests/**"]),
        ),
        unitTests(
            name: "PeriscopeCoreTests",
            bundleIdSuffix: "periscopecore",
            productDependency: "PeriscopeCore",
            sources: .paths(["//Shared/Periscope/PeriscopeCore/Tests/**"]),
            extraPackageProducts: ["JournalKit"],
        ),
        unitTests(
            name: "PeriscopeUITests",
            bundleIdSuffix: "periscopeui",
            productDependency: "PeriscopeUI",
            sources: .paths(["//Shared/Periscope/PeriscopeUI/Tests/**"]),
            extraPackageProducts: ["PeriscopeCore"],
        ),
        unitTests(
            name: "PeriscopeToolsTests",
            bundleIdSuffix: "periscopetools",
            productDependency: "PeriscopeTools",
            sources: .paths(["//Shared/Periscope/PeriscopeTools/Tests/**"]),
            extraPackageProducts: [
                "AccessibilitySnapshotParser",
                "PeriscopeCore",
                "PeriscopeUI",
            ],
        ),
        unitTests(
            name: "InspectorTests",
            bundleIdSuffix: "inspector",
            productDependency: "Inspector",
            sources: .paths(["//Shared/Inspector/Tests/**"]),
            extraPackageProducts: ["AccessibilitySnapshotParser"],
        ),
        unitTests(
            name: "FlyoverTests",
            bundleIdSuffix: "flyover",
            productDependency: "Flyover",
            sources: .paths(["//Shared/Flyover/Tests/**"]),
            resources: [.glob(pattern: "//Shared/Flyover/Tests/Fixtures/*.json")],
        ),
        unitTests(
            name: "SnapshotKitTests",
            bundleIdSuffix: "snapshotkit",
            productDependency: "SnapshotKit",
            sources: .paths(["//Shared/SnapshotKit/Tests/**"]),
        ),
        // The capture/compare pipeline's own regression tests. They render
        // through `renderSnapshotImage` (so they need the `StuffTestHost` key
        // window) but assert on probed pixels rather than LFS reference images,
        // so — unlike `StuffSnapshotTests` — this bundle is fast, has no
        // `__Snapshots__/`, and runs in the `Stuff-iOS-FullTests` scheme /
        // `test` CI job. `SnapshotKitTesting` embeds its dependency closure
        // (SnapshotKit, SnapshotTesting, AccessibilitySnapshot) into the
        // `.xctest`. Each hosted bundle resolves capture reads and writes
        // through its own SnapshotKit image.
        unitTests(
            name: "SnapshotKitTestingTests",
            bundleIdSuffix: "snapshotkittesting",
            productDependency: "SnapshotKitTesting",
            sources: .paths(["//Shared/SnapshotKitTesting/Tests/**"]),
            extraPackageProducts: ["SFSafeSymbols"],
        ),
        unitTests(
            name: "RegionKitTests",
            bundleIdSuffix: "regionkit",
            productDependency: "RegionKit",
            sources: .paths(["//Where/RegionKit/Tests/**"]),
        ),
        unitTests(
            name: "InstallerKitUITests",
            bundleIdSuffix: "installerkitui",
            productDependency: "InstallerKitUI",
            sources: .paths(["//Shared/InstallerKitUI/Tests/**"]),
        ),
        unitTests(
            name: "InstallerKitTests",
            bundleIdSuffix: "installerkit",
            productDependency: "InstallerKit",
            sources: .paths(["//Shared/InstallerKit/Tests/**"]),
        ),
        unitTests(
            name: "WhereCoreTests",
            bundleIdSuffix: "wherecore",
            productDependency: "WhereCore",
            sources: .paths(["//Where/WhereCore/Tests/**/*.swift"]),
            resources: [.folderReference(path: "//Where/WhereCore/Tests/Fixtures/Flights")],
            extraPackageProducts: ["RegionKit"],
        ),
        unitTests(
            name: "WherePresentationTests",
            bundleIdSuffix: "wherepresentation",
            productDependency: "WherePresentation",
            sources: .paths(["//Where/WherePresentation/Tests/**"]),
            extraPackageProducts: ["RegionKit", "SFSafeSymbols", "WhereCore"],
        ),
        unitTests(
            name: "WhereWidgetUITests",
            bundleIdSuffix: "wherewidgetui",
            productDependency: "WhereWidgetUI",
            sources: .paths(["//Where/WhereWidgetUI/Tests/**"]),
            extraPackageProducts: ["BroadwayUI", "RegionKit", "WhereCore", "WherePresentation"],
        ),
        unitTests(
            name: "WhereUITests",
            bundleIdSuffix: "whereui",
            productDependency: "WhereUI",
            sources: .paths(["//Where/WhereUI/Tests/**"]),
            // The parser initializes SwiftUI accessibility for hosted interaction tests,
            // including on fresh CI simulators with no accessibility tooling attached.
            extraPackageProducts: ["AccessibilitySnapshotParser", "LifecycleKit"],
        ),
        unitTests(
            name: "WhereIntentsTests",
            bundleIdSuffix: "whereintents",
            productDependency: "WhereIntents",
            sources: .paths(["//Where/WhereIntents/Tests/**"]),
        ),
        // Workspace.swift runs the image bundles together. Each module links its
        // own dependencies and records references beside the calling source file.
        //
        // Separate bundles are safe here because each `.xctest` gets its own
        // `StuffTestHost` process: measured on Xcode 27 by probing
        // `ProcessInfo.processIdentifier` from two bundles in one scheme, which
        // reported different PIDs on both a filtered and a full unfiltered run.
        // That matters specifically for these bundles, because each statically
        // embeds its own copy of `SnapshotKitTesting`, whose capture state is
        // module-global and therefore per copy (`_swizzleDepth` and the
        // override globals in `SafeAreaInsetsSwizzling.swift`,
        // `SnapshotCaptureLock`, the `UIView` category). Co-loaded into one
        // process those copies would fight over the single `UIView` method
        // exchange; in separate processes each is genuinely process-wide, as
        // its docs claim. If a future toolchain ever starts sharing one host
        // process across bundles, re-measure before adding another.
        //
        // `SnapshotCaptureFlagProbeTests` (in WhereUISnapshotTests) pins the
        // pipeline's `traitOverrides` write reaching a WhereUI-defined view's
        // `\.isCapturingSnapshot` read, so a toolchain that stopped coalescing
        // the two SnapshotKit copies in that bundle would fail loudly rather
        // than silently returning defaults.
        unitTests(
            name: "WhereUISnapshotTests",
            bundleIdSuffix: "whereui.snapshot",
            productDependency: "WhereUI",
            sources: .paths([
                "//Where/WhereUI/SnapshotTests/**",
                "//Where/WhereUI/Tests/Support/AdaptivePaneLoadFixture.swift",
                "//Where/WhereUI/Tests/Support/SnapshotWorldFixture.swift",
                "//Where/WhereUI/Tests/Support/TestStore.swift",
            ]),
            extraPackageProducts: ["SnapshotKitTesting"],
            environmentVariables: snapshotEnvironment,
        ),
        unitTests(
            name: "InstallerKitUISnapshotTests",
            bundleIdSuffix: "installerkitui.snapshot",
            productDependency: "InstallerKitUI",
            sources: .paths(["//Shared/InstallerKitUI/SnapshotTests/**"]),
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
            sources: .paths(["//Shared/Flyover/SnapshotTests/**"]),
            extraPackageProducts: ["SnapshotKitTesting"],
            environmentVariables: snapshotEnvironment,
        ),
        unitTests(
            name: "PeriscopeToolsSnapshotTests",
            bundleIdSuffix: "periscopetools.snapshot",
            productDependency: "PeriscopeTools",
            sources: .paths(["//Shared/Periscope/PeriscopeTools/SnapshotTests/**"]),
            extraPackageProducts: ["SnapshotKitTesting"],
            environmentVariables: snapshotEnvironment,
        ),
        unitTests(
            name: "InspectorSnapshotTests",
            bundleIdSuffix: "inspector.snapshot",
            productDependency: "Inspector",
            sources: .paths(["//Shared/Inspector/SnapshotTests/**"]),
            extraPackageProducts: ["SnapshotKitTesting"],
            environmentVariables: snapshotEnvironment,
        ),
        unitTests(
            name: "BroadwayCoreTests",
            bundleIdSuffix: "broadway.core",
            productDependency: "BroadwayCore",
            sources: .paths(["//Shared/Broadway/BroadwayCore/Tests/**"]),
        ),
        unitTests(
            name: "BroadwayUITests",
            bundleIdSuffix: "broadway.ui",
            productDependency: "BroadwayUI",
            sources: .paths(["//Shared/Broadway/BroadwayUI/Tests/**"]),
            extraPackageProducts: [
                "BroadwayCore",
            ],
        ),
    ]),
    schemes: individualTestSchemes(in: testProject),
)
