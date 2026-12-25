// swift-tools-version: 6.2
import CompilerPluginSupport
import PackageDescription

let package = Package(
    name: "Stuff",
    defaultLocalization: "en",
    platforms: [
        .iOS("27.1"),
        .macOS(.v26),
    ],
    products: [
        .library(name: "MrReviewAPI", targets: ["MrReviewAPI"]),
        .library(name: "MrReviewCore", targets: ["MrReviewCore"]),
        .library(name: "MrReviewServiceStorage", targets: ["MrReviewServiceStorage"]),
        .library(name: "MrReviewUI", targets: ["MrReviewUI"]),
        .library(name: "InstallerKit", targets: ["InstallerKit"]),
        .library(name: "InstallerKitUI", targets: ["InstallerKitUI"]),
        .library(name: "CreditKit", targets: ["CreditKit"]),
        .library(name: "LifecycleKit", targets: ["LifecycleKit"]),
        .library(name: "LifecycleKitUI", targets: ["LifecycleKitUI"]),
        .library(name: "JournalKit", targets: ["JournalKit"]),
        .library(name: "PeriscopeCore", targets: ["PeriscopeCore"]),
        .library(name: "PeriscopeUI", targets: ["PeriscopeUI"]),
        .library(name: "PeriscopeTools", targets: ["PeriscopeTools"]),
        .library(name: "Inspector", targets: ["Inspector"]),
        .library(name: "Flyover", targets: ["Flyover"]),
        .library(name: "SnapshotKit", targets: ["SnapshotKit"]),
        .library(name: "SnapshotKitTesting", targets: ["SnapshotKitTesting"]),
        .library(name: "TestHostSupport", targets: ["TestHostSupport"]),
        .library(name: "RegionKit", targets: ["RegionKit"]),
        .library(name: "WhereCrashReporting", targets: ["WhereCrashReporting"]),
        .library(name: "WhereCore", targets: ["WhereCore"]),
        .library(name: "WherePresentation", targets: ["WherePresentation"]),
        .library(name: "WhereWidgetUI", targets: ["WhereWidgetUI"]),
        .library(name: "WhereUI", targets: ["WhereUI"]),
        .library(name: "WhereIntents", targets: ["WhereIntents"]),
        .library(name: "BroadwayCore", targets: ["BroadwayCore"]),
        .library(name: "BroadwayUI", targets: ["BroadwayUI"]),
    ],
    dependencies: [
        .package(
            url: "https://github.com/RoyalPineapple/BumperBowling.git",
            branch: "main",
        ),
        .package(url: "https://github.com/weichsel/ZIPFoundation", from: "0.9.20"),
        .package(url: "https://github.com/bitdriftlabs/capture-ios.git", from: "0.23.11"),
        // Snapshot-testing engine + accessibility parser. Consumed only by
        // SnapshotKitTesting and test bundles, never a shipping app.
        .package(url: "https://github.com/pointfreeco/swift-snapshot-testing", from: "1.19.7"),
        .package(url: "https://github.com/cashapp/AccessibilitySnapshot", from: "0.13.1"),
        .package(url: "https://github.com/SFSafeSymbols/SFSafeSymbols", from: "7.0.0"),
        .package(url: "https://github.com/swiftlang/swift-syntax", exact: "603.0.2"),
    ],
    targets: [
        .target(
            name: "MrReviewAPI",
            path: "Apple/Apps/MrReview/API/Sources/MrReviewAPI",
        ),
        .target(
            name: "MrReviewServiceStorage",
            path: "Apple/Apps/MrReview/Tools/Sources/MrReviewServiceStorage",
        ),
        .target(
            name: "MrReviewCore",
            dependencies: [.target(name: "MrReviewAPI"), .target(name: "CreditKit")],
            path: "Apple/Apps/MrReview/MrReviewCore/Sources",
        ),
        .target(
            name: "MrReviewUI",
            dependencies: [
                .target(name: "CreditKit"),
                .target(name: "MrReviewCore"),
                .target(name: "MrReviewAPI"),
                .target(name: "BroadwayCore"),
                .target(name: "BroadwayUI"),
                .target(name: "LifecycleKit"),
                .target(name: "LifecycleKitUI"),
                .target(name: "SnapshotKit"),
                .product(name: "SFSafeSymbols", package: "SFSafeSymbols"),
            ],
            path: "Apple/Apps/MrReview/MrReviewUI/Sources",
            resources: [.copy("ProtocolAssets"), .copy("IconPreviews")],
        ),
        .macro(
            name: "PeriscopeMacros",
            dependencies: [
                .product(name: "SwiftCompilerPlugin", package: "swift-syntax"),
                .product(name: "SwiftDiagnostics", package: "swift-syntax"),
                .product(name: "SwiftParser", package: "swift-syntax"),
                .product(name: "SwiftSyntax", package: "swift-syntax"),
                .product(name: "SwiftSyntaxBuilder", package: "swift-syntax"),
                .product(name: "SwiftSyntaxMacros", package: "swift-syntax"),
            ],
            path: "Apple/Shared/Periscope/PeriscopeMacros/Sources",
        ),
        .target(
            name: "InstallerKit",
            dependencies: [.target(name: "PeriscopeCore")],
            path: "Apple/Shared/InstallerKit/Sources",
        ),
        .target(
            name: "InstallerKitUI",
            dependencies: [
                .target(name: "InstallerKit"),
                .target(name: "BroadwayCore"),
                .target(name: "BroadwayUI"),
                .target(name: "SnapshotKit"),
                .product(name: "SFSafeSymbols", package: "SFSafeSymbols"),
            ],
            path: "Apple/Shared/InstallerKitUI/Sources",
            resources: [.process("Resources")],
        ),
        .target(
            name: "CreditKit",
            path: "Apple/Shared/CreditKit/Sources",
        ),
        .target(
            name: "LifecycleKit",
            path: "Apple/Shared/LifecycleKit/Sources",
        ),
        .target(
            name: "LifecycleKitUI",
            dependencies: [
                .target(name: "LifecycleKit"),
                .product(name: "SFSafeSymbols", package: "SFSafeSymbols"),
            ],
            path: "Apple/Shared/LifecycleKitUI/Sources",
            resources: [
                .process("Resources"),
            ],
        ),
        .target(
            name: "JournalKit",
            path: "Apple/Shared/JournalKit/Sources",
        ),
        .target(
            name: "PeriscopeCore",
            dependencies: [
                .target(name: "JournalKit"),
                .target(name: "PeriscopeMacros"),
            ],
            path: "Apple/Shared/Periscope/PeriscopeCore/Sources",
        ),
        .target(
            name: "PeriscopeUI",
            dependencies: [
                .target(name: "PeriscopeCore"),
            ],
            path: "Apple/Shared/Periscope/PeriscopeUI/Sources",
        ),
        .target(
            name: "PeriscopeTools",
            dependencies: [
                .target(name: "PeriscopeCore"),
                .target(name: "PeriscopeUI"),
                .target(name: "BroadwayCore"),
                .target(name: "BroadwayUI"),
                .product(name: "SFSafeSymbols", package: "SFSafeSymbols"),
            ],
            path: "Apple/Shared/Periscope/PeriscopeTools/Sources",
        ),
        .target(
            name: "Inspector",
            dependencies: [
                .target(name: "BroadwayCore"),
                .product(name: "SFSafeSymbols", package: "SFSafeSymbols"),
            ],
            path: "Apple/Shared/Inspector/Sources",
        ),
        .target(
            name: "Flyover",
            dependencies: [
                .target(name: "BroadwayCore"),
                .target(name: "BroadwayUI"),
                .target(name: "SnapshotKit"),
                .product(name: "SFSafeSymbols", package: "SFSafeSymbols"),
            ],
            path: "Apple/Shared/Flyover/Sources",
        ),
        .target(
            name: "SnapshotKit",
            path: "Apple/Shared/SnapshotKit/Sources",
            resources: [.process("Resources")],
        ),
        .target(
            name: "SnapshotKitTesting",
            dependencies: [
                .target(name: "SnapshotKit"),
                .target(name: "TestHostSupport"),
                .product(name: "SnapshotTesting", package: "swift-snapshot-testing"),
                // Keep the focused Core + SwiftUI renderer products: the
                // umbrella additionally pulls in AccessibilitySnapshot's own
                // SnapshotTesting integration, widening every consuming test
                // bundle's statically embedded closure for no benefit.
                .product(name: "AccessibilitySnapshotCore", package: "AccessibilitySnapshot"),
                .product(name: "AccessibilitySnapshotPreviews", package: "AccessibilitySnapshot"),
            ],
            path: "Apple/Shared/SnapshotKitTesting/Sources",
        ),
        .target(
            name: "TestHostSupport",
            path: "Apple/Shared/TestHostSupport/Sources",
        ),
        .target(
            name: "RegionKit",
            dependencies: [
                .target(name: "PeriscopeCore"),
            ],
            path: "Apple/Apps/Where/RegionKit/Sources",
            resources: [
                .process("Resources/Localizable.xcstrings"),
                .process("Resources/regions.json"),
                .copy("Resources/Regions"),
            ],
        ),
        .target(
            name: "WhereCrashReporting",
            dependencies: [
                .product(name: "Capture", package: "capture-ios"),
            ],
            path: "Apple/Apps/Where/WhereCrashReporting/Sources",
        ),
        .target(
            name: "WhereCore",
            dependencies: [
                .target(name: "InstallerKit"),
                .target(name: "CreditKit"),
                .target(name: "JournalKit"),
                .target(name: "PeriscopeCore"),
                .target(name: "RegionKit"),
                .product(name: "ZIPFoundation", package: "ZIPFoundation"),
            ],
            path: "Apple/Apps/Where/WhereCore/Sources",
            exclude: [
                "DataResolution/AGENTS.md",
                "DataResolution/Flights/AGENTS.md",
            ],
            resources: [
                .process("Resources"),
            ],
        ),
        .target(
            name: "WherePresentation",
            dependencies: [
                .target(name: "RegionKit"),
                .target(name: "WhereCore"),
                .product(name: "SFSafeSymbols", package: "SFSafeSymbols"),
            ],
            path: "Apple/Apps/Where/WherePresentation/Sources",
            resources: [.process("Resources")],
        ),
        .target(
            name: "WhereWidgetUI",
            dependencies: [
                .target(name: "BroadwayCore"),
                .target(name: "BroadwayUI"),
                .target(name: "RegionKit"),
                .target(name: "SnapshotKit"),
                .target(name: "WhereCore"),
                .target(name: "WherePresentation"),
                .product(name: "SFSafeSymbols", package: "SFSafeSymbols"),
            ],
            path: "Apple/Apps/Where/WhereWidgetUI/Sources",
            resources: [.process("Resources")],
        ),
        .target(
            name: "WhereUI",
            dependencies: [
                .target(name: "InstallerKitUI"),
                .target(name: "InstallerKit"),
                .target(name: "WhereCore"),
                .target(name: "WherePresentation"),
                .target(name: "WhereWidgetUI"),
                .target(name: "BroadwayCore"),
                .target(name: "BroadwayUI"),
                .target(name: "CreditKit"),
                .target(name: "Flyover"),
                .target(name: "LifecycleKit"),
                .target(name: "LifecycleKitUI"),
                .target(name: "PeriscopeCore"),
                .target(name: "PeriscopeTools"),
                .target(name: "PeriscopeUI"),
                .target(name: "RegionKit"),
                .target(name: "SnapshotKit"),
                .target(name: "Inspector"),
                .product(name: "SFSafeSymbols", package: "SFSafeSymbols"),
            ],
            path: "Apple/Apps/Where/WhereUI/Sources",
            resources: [
                .process("Resources"),
            ],
        ),
        .target(
            name: "WhereIntents",
            dependencies: [
                .target(name: "PeriscopeCore"),
                .target(name: "RegionKit"),
                .target(name: "WhereCore"),
                .target(name: "WherePresentation"),
                .target(name: "WhereUI"),
            ],
            path: "Apple/Apps/Where/WhereIntents/Sources",
            resources: [
                .process("Resources"),
            ],
        ),
        .target(
            name: "BroadwayCore",
            path: "Apple/Shared/Broadway/BroadwayCore/Sources",
        ),
        .target(
            name: "BroadwayUI",
            dependencies: [
                .target(name: "BroadwayCore"),
            ],
            path: "Apple/Shared/Broadway/BroadwayUI/Sources",
        ),
        .testTarget(
            name: "PeriscopeMacrosTests",
            dependencies: [
                .target(name: "PeriscopeMacros"),
                .product(
                    name: "SwiftParser",
                    package: "swift-syntax",
                    condition: .when(platforms: [.macOS]),
                ),
                .product(
                    name: "SwiftSyntax",
                    package: "swift-syntax",
                    condition: .when(platforms: [.macOS]),
                ),
                .product(
                    name: "SwiftSyntaxBuilder",
                    package: "swift-syntax",
                    condition: .when(platforms: [.macOS]),
                ),
                .product(
                    name: "SwiftSyntaxMacros",
                    package: "swift-syntax",
                    condition: .when(platforms: [.macOS]),
                ),
                .product(
                    name: "SwiftSyntaxMacrosTestSupport",
                    package: "swift-syntax",
                    condition: .when(platforms: [.macOS]),
                ),
            ],
            path: "Apple/Shared/Periscope/PeriscopeMacros/Tests",
        ),
    ],
)
