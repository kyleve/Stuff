// swift-tools-version: 6.2

import PackageDescription

#if TUIST
    import ProjectDescription

    /// The always-on review Mac runs 27.0. Build only the linked libraries
    /// for that Catalyst baseline. iOS and other apps retain their own floors.
    let readerCatalyst: SettingsDictionary = ["IPHONEOS_DEPLOYMENT_TARGET[sdk=macosx*]": "27.0"]

    /// RegionKit's resources stay in its framework. Its two runtime dependencies
    /// share the same images with the app and both extensions.
    let packageSettings = PackageSettings(
        productTypes: [
            "JournalKit": .framework,
            "PeriscopeCore": .framework,
            "RegionKit": .framework,
        ],
        baseSettings: .settings(
            base: ["STRING_CATALOG_GENERATE_SYMBOLS": "YES"],
            configurations: [
                .debug(name: "Debug"),
                .release(name: "Beta"),
                .release(name: "Release"),
            ],
        ),
        targetSettings: [
            "BroadwayCore": readerCatalyst,
            "BroadwayUI": readerCatalyst,
            "CreditKit": readerCatalyst,
            "Inspector": readerCatalyst,
            "LifecycleKit": readerCatalyst,
            "LifecycleKitUI": readerCatalyst,
            "MrReviewAPI": readerCatalyst,
            "MrReviewCore": readerCatalyst,
            "MrReviewServiceStorage": readerCatalyst,
            "MrReviewUI": readerCatalyst,
            "SnapshotKit": readerCatalyst,

            "JournalKit": [
                "APPLICATION_EXTENSION_API_ONLY": "YES",
                "PRODUCT_BUNDLE_IDENTIFIER": "com.stuff.journalkit",
            ],
            "PeriscopeCore": [
                "APPLICATION_EXTENSION_API_ONLY": "YES",
                "PRODUCT_BUNDLE_IDENTIFIER": "com.stuff.periscopecore",
            ],
            "RegionKit": [
                "APPLICATION_EXTENSION_API_ONLY": "YES",
                "PRODUCT_BUNDLE_IDENTIFIER": "com.stuff.regionkit",
            ],
            "WherePresentation": ["APPLICATION_EXTENSION_API_ONLY": "YES"],
            "WhereWidgetUI": ["APPLICATION_EXTENSION_API_ONLY": "YES"],
            "SnapshotKitTesting": ["ENABLE_TESTING_SEARCH_PATHS": "YES"],
        ],
    )
#endif

let package = Package(
    name: "StuffProjectDependencies",
    dependencies: [
        .package(path: ".."),
        .package(url: "https://github.com/sparkle-project/Sparkle.git", exact: "2.10.1"),
    ],
)
