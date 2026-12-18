import ProjectDescription
import ProjectDescriptionHelpers

private struct Installer {
    let appID: String

    func apply(to settings: inout SettingsDictionary) {
        settings["INSTALLER_APP_ID"] = .string(appID)
        settings["INSTALLER_REPOSITORY_URL"] = "https://github.com/kyleve/Stuff"
        settings["INSTALLER_FEED_URL"] = "https://kyleve.github.io/Stuff/updates.json"
        // The archive command supplies the published channel, run and attempt.
        settings["INSTALLER_CHANNEL"] = "local"
    }
}

private func applyAdHocProfile(_ profile: String, to settings: inout SettingsDictionary) {
    // Leave local signing, simulator builds and Mac Catalyst untouched.
    guard !profile.isEmpty else { return }
    settings["CODE_SIGN_STYLE[sdk=iphoneos*]"] = "Manual"
    settings["CODE_SIGN_IDENTITY[sdk=iphoneos*]"] = "Apple Distribution"
    settings["PROVISIONING_PROFILE_SPECIFIER[sdk=iphoneos*]"] = .string(profile)
}

private struct WhereAudience {
    let schemeName: String
    let configuration: Configuration
    let condition: String
    let value: String
    let displayName: String
    let appBundleID: String
    let widgetBundleID: String
    let shareBundleID: String
    let appGroupIdentifier: String
    let primaryAppIconName: String
    let installer: Installer?
}

private let whereAudiences: [WhereAudience] = [
    WhereAudience(
        schemeName: "Where Development",
        configuration: .development,
        condition: "WHERE_DEVELOPMENT",
        value: "development",
        displayName: "Where Dev",
        appBundleID: "com.stuff.where.development",
        widgetBundleID: "com.stuff.where.development.widgets",
        shareBundleID: "com.stuff.where.development.share",
        appGroupIdentifier: "group.com.stuff.where.development",
        primaryAppIconName: "AppIcon",
        installer: .init(appID: "where"),
    ),
    WhereAudience(
        schemeName: "Where Beta",
        configuration: .beta,
        condition: "WHERE_BETA",
        value: "beta",
        displayName: "Where",
        appBundleID: "com.stuff.where",
        widgetBundleID: "com.stuff.where.widgets",
        shareBundleID: "com.stuff.where.share",
        appGroupIdentifier: "group.com.stuff.where",
        primaryAppIconName: "AppIcon",
        installer: nil,
    ),
    WhereAudience(
        schemeName: "Where App Store",
        configuration: .appStore,
        condition: "WHERE_APP_STORE",
        value: "appStore",
        displayName: "Where",
        appBundleID: "com.stuff.where",
        widgetBundleID: "com.stuff.where.widgets",
        shareBundleID: "com.stuff.where.share",
        appGroupIdentifier: "group.com.stuff.where",
        primaryAppIconName: "AppIcon",
        installer: nil,
    ),
]

private enum WhereHostTarget {
    case app
    case widget
    case share

    /// CI supplies the UUID of each installed ad hoc profile. Empty values
    /// retain Xcode's normal signing behavior for local development.
    var adhocProfile: String {
        switch self {
            case .app: Environment.whereAdhocAppProfile.getString(default: "")
            case .widget: Environment.whereAdhocWidgetProfile.getString(default: "")
            case .share: Environment.whereAdhocShareProfile.getString(default: "")
        }
    }

    func bundleID(for audience: WhereAudience) -> String {
        switch self {
            case .app: audience.appBundleID
            case .widget: audience.widgetBundleID
            case .share: audience.shareBundleID
        }
    }
}

private func whereHostSettings(
    _ target: WhereHostTarget,
    base: SettingsDictionary = [:],
) -> Settings {
    .settings(
        base: base,
        configurations: whereAudiences.map { audience in
            var settings: SettingsDictionary = [
                "PRODUCT_BUNDLE_IDENTIFIER": .string(target.bundleID(for: audience)),
                "SWIFT_ACTIVE_COMPILATION_CONDITIONS": .string(
                    "$(inherited) \(audience.condition)",
                ),
                "WHERE_APP_GROUP_IDENTIFIER": .string(audience.appGroupIdentifier),
                "WHERE_AUDIENCE": .string(audience.value),
                "WHERE_DISPLAY_NAME": .string(audience.displayName),
                "WHERE_PRIMARY_APP_ICON_NAME": .string(audience.primaryAppIconName),
            ]
            if case .app = target {
                settings["ASSETCATALOG_COMPILER_APPICON_NAME"] = .string(audience
                    .primaryAppIconName)
                audience.installer?.apply(to: &settings)
            }
            if case .debug = audience.configuration.variant {
                applyAdHocProfile(target.adhocProfile, to: &settings)
            }
            var configuration = audience.configuration
            configuration.settings = settings
            return configuration
        },
    )
}

private let reviewDevelopment: Configuration = {
    var configuration = Configuration.development
    Installer(appID: "mrreview").apply(to: &configuration.settings)
    configuration.settings["ENABLE_USER_SCRIPT_SANDBOXING[sdk=iphone*]"] = "NO"
    applyAdHocProfile(
        Environment.mrReviewAdhocAppProfile.getString(default: ""),
        to: &configuration.settings,
    )
    return configuration
}()

/// Request the app’s own group so Catalyst signing includes the application
/// identifier required by the data protection Keychain.
let reviewEntitlements: Entitlements = .dictionary([
    "keychain-access-groups": .array(
        [.string("$(AppIdentifierPrefix)$(PRODUCT_BUNDLE_IDENTIFIER)")],
    ),
])

/// App Group shared by the Where app, its widget extension, and its share
/// extension so every audience's processes see the same on-disk SwiftData
/// store and widget snapshot JSON. The host injects the matching build setting
/// into WhereCore; no package target owns a global App Group identifier.
let whereAppGroupEntitlements: Entitlements = .dictionary([
    "com.apple.security.application-groups": .array([
        .string("$(WHERE_APP_GROUP_IDENTIFIER)"),
    ]),
])

/// The app additionally owns the CloudKit container that mirrors its
/// SwiftData store. Extensions deliberately keep the App Group-only
/// entitlement above: they write the shared local store and let the app's
/// CloudKit-backed container publish those changes when it next opens.
let whereAppEntitlements: Entitlements = .dictionary([
    // Xcode replaces this development placeholder with the environment from
    // the selected provisioning profile. Keeping the entitlement in the
    // target is what makes automatic signing request Push Notifications.
    "aps-environment": .string("development"),
    "com.apple.security.application-groups": .array([
        .string("$(WHERE_APP_GROUP_IDENTIFIER)"),
    ]),
    "com.apple.developer.icloud-container-identifiers": .array([
        .string("iCloud.com.stuff.where"),
    ]),
    "com.apple.developer.icloud-services": .array([.string("CloudKit")]),
    "com.apple.developer.ubiquity-kvstore-identifier": .string(
        "$(TeamIdentifierPrefix)com.stuff.where",
    ),
])

private let whereAudienceSchemes: [Scheme] = [
    // Reserve the autogenerated target scheme's name but keep audience-neutral
    // entry points out of Xcode's visible scheme picker.
    .scheme(
        name: "Where",
        shared: true,
        hidden: true,
        buildAction: .buildAction(targets: ["Where"]),
        runAction: .runAction(configuration: Configuration.development.name, executable: "Where"),
    ),
] + whereAudiences.map { audience in
    let testAction: TestAction? = switch audience.configuration.variant {
        case .debug: .targets(
                ["WhereTests"],
                configuration: audience.configuration.name,
            )
        case .release: nil
    }
    return .scheme(
        name: audience.schemeName,
        shared: true,
        buildAction: .buildAction(targets: ["Where"]),
        testAction: testAction,
        runAction: .runAction(
            configuration: audience.configuration.name,
            executable: "Where",
        ),
        archiveAction: .archiveAction(configuration: audience.configuration.name),
    )
}

let project = Project(
    name: "Stuff",
    options: projectOptions,
    settings: projectSettings,
    targets: [
        .target(
            name: "Where",
            destinations: destinations,
            product: .app,
            bundleId: "com.stuff.where",
            deploymentTargets: deployment,
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": .string("$(WHERE_DISPLAY_NAME)"),
                "UILaunchScreen": .dictionary([:]),
                "UIApplicationSupportsIndirectInputEvents": .boolean(true),
                "UIBackgroundModes": .array([.string("remote-notification")]),
                // Stated explicitly rather than left to Tuist's `1.0` / `1`
                // defaults, because Settings > About shows them: the version a
                // user reads off the screen should be one this manifest chose.
                "CFBundleShortVersionString": .string("1.0"),
                "CFBundleVersion": .string("1"),
                "WhereAudience": .string("$(WHERE_AUDIENCE)"),
                "WhereAppGroupIdentifier": .string("$(WHERE_APP_GROUP_IDENTIFIER)"),
                "WherePrimaryAppIconName": .string("$(WHERE_PRIMARY_APP_ICON_NAME)"),
                "NSLocationWhenInUseUsageDescription": .string(
                    "Where uses your location to figure out which region you're in.",
                ),
                "NSLocationAlwaysAndWhenInUseUsageDescription": .string(
                    "Where checks your location in the background so it can log which region you're in each day.",
                ),
            ]),
            sources: .paths(["//Apple/Apps/Where/Where/Sources/**"]),
            resources: [.glob(pattern: "//Apple/Apps/Where/Where/Resources/**")],
            // Tuist links Capture statically and leaves its privacy manifest behind.
            // Embedding the XCFramework lets Xcode select the platform slice and keep
            // the manifest in Capture.framework without copying the static library.
            copyFiles: [
                .frameworks(
                    name: "Embed Capture",
                    files: [.folderReference(
                        path: "//Tuist/.build/artifacts/capture-ios/Capture/Capture.xcframework",
                        codeSignOnCopy: true,
                    )],
                ),
            ],
            entitlements: whereAppEntitlements,
            // Writes `WhereGitSHA` / `WhereGitStatus` into the built Info.plist
            // for Settings > About. A *post* script so it lands after "Process
            // Info.plist" and before signing, and `basedOnDependencyAnalysis:
            // false` so an unchanged source tree still re-stamps a new commit.
            scripts: [
                .post(
                    path: "//Apple/Apps/Where/Where/Scripts/stamp-build-info.sh",
                    name: "Stamp Build Info",
                    basedOnDependencyAnalysis: false,
                ),
            ],
            dependencies: [
                .external(name: "Inspector"),
                .external(name: "InstallerKit"),
                .external(name: "LifecycleKit"),
                .external(name: "PeriscopeCore"),
                .external(name: "RegionKit"),
                .external(name: "WhereCore"),
                .external(name: "WhereCrashReporting"),
                .external(name: "WhereIntents"),
                .external(name: "WhereUI"),
                .target(name: "WhereWidgets"),
                .target(name: "WhereShareExtension"),
            ],
            // Compile every `*.appiconset` in `AppIcon.xcassets` into the build and
            // auto-write the `CFBundleAlternateIcons` plist entries, so the asset
            // catalog itself is the source of truth for which alternate icons exist
            // (the `./icons` script just adds/removes sets — no names list to keep
            // in sync here). Each audience descriptor chooses its primary from
            // those sets. Where ships no custom global accent color (it tints
            // per-region in SwiftUI), so clear the name actool otherwise looks
            // for — an unset `AccentColor` warns.
            settings: whereHostSettings(.app, base: [
                "ASSETCATALOG_COMPILER_INCLUDE_ALL_APPICON_ASSETS": "YES",
                "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "",
                "ASSETCATALOG_COMPILER_OPTIMIZATION": "space",
                // Tuist's Copy Files phase keeps Capture's headers and Swift modules.
                // Omit development files when copying bundles into the app.
                "REMOVE_HEADER_DIRECTORIES": "YES",
            ]),
        ),
        .target(
            name: "WhereWidgets",
            destinations: destinations,
            product: .appExtension,
            bundleId: "com.stuff.where.widgets",
            deploymentTargets: deployment,
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": .string("$(WHERE_DISPLAY_NAME)"),
                "WhereAudience": .string("$(WHERE_AUDIENCE)"),
                "WhereAppGroupIdentifier": .string("$(WHERE_APP_GROUP_IDENTIFIER)"),
                "NSExtension": .dictionary([
                    "NSExtensionPointIdentifier": .string("com.apple.widgetkit-extension"),
                ]),
            ]),
            sources: .paths(["//Apple/Apps/Where/WhereWidgets/Sources/**"]),
            resources: [.glob(pattern: "//Apple/Apps/Where/WhereWidgets/Resources/**")],
            entitlements: whereAppGroupEntitlements,
            dependencies: [
                .external(name: "PeriscopeCore"),
                .external(name: "RegionKit"),
                .external(name: "WhereCore"),
                .external(name: "WhereWidgetUI"),
            ],
            settings: whereHostSettings(.widget),
        ),
        .target(
            name: "WhereShareExtension",
            destinations: destinations,
            product: .appExtension,
            bundleId: "com.stuff.where.share",
            deploymentTargets: deployment,
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": .string("$(WHERE_DISPLAY_NAME)"),
                "WhereAudience": .string("$(WHERE_AUDIENCE)"),
                "WhereAppGroupIdentifier": .string("$(WHERE_APP_GROUP_IDENTIFIER)"),
                "NSExtension": .dictionary([
                    "NSExtensionPointIdentifier": .string("com.apple.share-services"),
                    "NSExtensionPrincipalClass": .string(
                        "$(PRODUCT_MODULE_NAME).ShareViewController",
                    ),
                    // Offer the share action for the content Where can back a
                    // day-count claim with: images, files (PDFs, `.pkpass`
                    // tickets, `.eml` emails), plain text, and web URLs.
                    "NSExtensionAttributes": .dictionary([
                        "NSExtensionActivationRule": .dictionary([
                            "NSExtensionActivationSupportsImageWithMaxCount": .integer(20),
                            "NSExtensionActivationSupportsFileWithMaxCount": .integer(20),
                            "NSExtensionActivationSupportsText": .boolean(true),
                            "NSExtensionActivationSupportsWebURLWithMaxCount": .integer(20),
                        ]),
                    ]),
                ]),
            ]),
            sources: .paths(["//Apple/Apps/Where/WhereShareExtension/Sources/**"]),
            resources: [.glob(pattern: "//Apple/Apps/Where/WhereShareExtension/Resources/**")],
            entitlements: whereAppGroupEntitlements,
            dependencies: [
                .external(name: "PeriscopeCore"),
                .external(name: "SFSafeSymbols"),
                .external(name: "WhereCore"),
                .external(name: "WherePresentation"),
            ],
            settings: whereHostSettings(.share),
        ),
        .target(
            name: "MrReviewServer",
            destinations: [.mac],
            product: .app,
            bundleId: "com.stuff.mrreview.server",
            deploymentTargets: .macOS("27.0"),
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": .string("Mr Review Server"),
                "NSPrincipalClass": .string("NSApplication"),
            ]),
            sources: .paths(["//Apple/Apps/MrReview/Tools/ServerApp/Sources/**"]),
            resources: [
                .glob(
                    pattern: "//Apple/Apps/MrReview/Tools/ServerApp/Resources/ReviewServer.icon/icon.json",
                ),
                .glob(
                    pattern: "//Apple/Apps/MrReview/Tools/ServerApp/Resources/ServerMenuTemplate.pdf",
                ),
            ],
            dependencies: [
                .external(name: "LifecycleKit"),
                .external(name: "MrReviewAPI"),
                .external(name: "SFSafeSymbols"),
            ],
            settings: .settings(base: [
                "ASSETCATALOG_COMPILER_APPICON_NAME": "ReviewServer",
                "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "",
                "ENABLE_APP_SANDBOX": "NO",
                "ENABLE_HARDENED_RUNTIME": "YES",
            ]),
        ),
        .target(
            name: "MrReviewUpdates",
            destinations: [.mac],
            product: .bundle,
            bundleId: "com.stuff.mrreview.updates",
            deploymentTargets: .macOS("27.0"),
            infoPlist: .extendingDefault(with: [
                "NSPrincipalClass": .string("MrReviewUpdates"),
            ]),
            sources: .paths(["//Apple/Apps/MrReview/Tools/MacUpdates/Plugin.swift"]),
            resources: [.glob(pattern: "//Apple/Apps/MrReview/Tools/MacUpdates/attribution.json")],
            dependencies: [.external(name: "Sparkle")],
            settings: .settings(base: [
                "LD_RUNPATH_SEARCH_PATHS": "$(inherited) @loader_path/../Frameworks",
                "SKIP_INSTALL": "YES",
            ]),
        ),
        .target(
            name: "MrReview",
            destinations: [.iPhone, .iPad, .macCatalyst],
            product: .app,
            bundleId: "com.stuff.mrreview",
            deploymentTargets: deployment,
            infoPlist: .extendingDefault(with: [
                "CFBundleDisplayName": .string("Mr Review"),
                "CFBundleURLTypes": .array([.dictionary([
                    "CFBundleURLName": .string("com.stuff.mrreview.review"),
                    "CFBundleURLSchemes": .array([.string("mrreview")]),
                ])]),
                "UILaunchScreen": .dictionary([:]),
                "UIApplicationSupportsIndirectInputEvents": .boolean(true),
                "UIApplicationSceneManifest": .dictionary([
                    "UIApplicationSupportsMultipleScenes": .boolean(true),
                    "UISceneConfigurations": .dictionary([:]),
                ]),
            ]),
            sources: .paths(["//Apple/Apps/MrReview/App/Sources/**"]),
            resources: [
                .glob(pattern: "//Apple/Apps/MrReview/App/Resources/attribution.json"),
                // Match a regular file so clean runners discover each Icon Composer
                // package even when macOS treats its directory as an ordinary folder.
                .glob(pattern: "//Apple/Apps/MrReview/App/Resources/*.icon/icon.json"),
            ],
            entitlements: reviewEntitlements,
            scripts: [
                .post(
                    script: #"""
                    set -e
                    # Installer archives run independently of simulator tests. A missing
                    # catalog would otherwise leave the picker with no installed icons.
                    if [ "$PLATFORM_NAME" = iphoneos ] && [ "$ACTION" = install ]; then
                        plist="$TARGET_BUILD_DIR/$INFOPLIST_PATH"
                        require_icon() {
                            if [ "$(plutil -extract "$1.CFBundleIconName" raw "$plist")" != "$2" ]; then
                                echo "error: Missing Mr Review icon $2 at $1 in the iOS archive" >&2
                                exit 1
                            fi
                        }
                        for icons in CFBundleIcons 'CFBundleIcons~ipad'; do
                            require_icon "$icons.CFBundlePrimaryIcon" "$ASSETCATALOG_COMPILER_APPICON_NAME"
                            for name in $ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES; do
                                require_icon "$icons.CFBundleAlternateIcons.$name" "$name"
                            done
                        done
                    fi
                    if [ "$PLATFORM_NAME" != macosx ] && [ "$INSTALLER_APP_ID" = mrreview ]; then
                        bash "$STUFF_ROOT/Tools/InstallerKit/stamp-installer-info.sh"
                    fi
                    """#,
                    name: "Stamp Installer Info",
                    basedOnDependencyAnalysis: false,
                ),
            ],
            dependencies: [
                .target(name: "MrReviewUpdates", condition: .when([.catalyst])),
                .external(name: "Inspector"),
                .external(name: "InstallerKit", condition: .when([.ios])),
                .external(name: "InstallerKitUI", condition: .when([.ios])),
                .external(name: "MrReviewCore"),
                .external(name: "MrReviewServiceStorage"),
                .external(name: "MrReviewUI"),
            ],
            settings: .settings(base: [
                "ASSETCATALOG_COMPILER_APPICON_NAME": "Dapper",
                "ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES": "Original Editor",
                "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "",
                "IPHONEOS_DEPLOYMENT_TARGET[sdk=macosx*]": "27.0",
                "CODE_SIGN_IDENTITY[sdk=macosx*]": "Apple Development",
                "DERIVE_MACCATALYST_PRODUCT_BUNDLE_IDENTIFIER": "NO",
            ], configurations: [reviewDevelopment, .beta, .appStore]),
        ),
        .target(
            name: "MrReviewTests",
            destinations: destinations,
            product: .unitTests,
            bundleId: "com.stuff.mrreview.tests",
            deploymentTargets: deployment,
            sources: .paths(["//Apple/Apps/MrReview/App/Tests/**"]),
            dependencies: [
                .target(name: "MrReview"),
                .external(name: "InstallerKit", condition: .when([.ios])),
                .external(name: "MrReviewCore"),
                .external(name: "CreditKit"),
            ],
        ),
        .target(
            name: "RegionViewer",
            destinations: [.iPhone, .iPad, .macCatalyst],
            product: .app,
            bundleId: "com.stuff.regionviewer",
            deploymentTargets: deployment,
            infoPlist: .extendingDefault(with: [
                "UILaunchScreen": .dictionary([:]),
                "UIApplicationSupportsIndirectInputEvents": .boolean(true),
            ]),
            sources: .paths(["//Apple/Apps/Where/RegionViewer/Sources/**"]),
            resources: [.glob(pattern: "//Apple/Apps/Where/RegionViewer/Resources/**")],
            // No App Group entitlement — the viewer only reads bundled GeoJSON
            // (embedded via the RegionKit dependency), never the app's store.
            dependencies: [
                .external(name: "RegionKit"),
                .external(name: "WhereCore"),
                .external(name: "WhereUI"),
            ],
            // This developer tool ships no custom app icon or accent color, so
            // clear the names the asset-catalog compiler otherwise requires
            // (its `Resources/Assets.xcassets` is intentionally empty).
            settings: .settings(base: [
                "ASSETCATALOG_COMPILER_APPICON_NAME": "",
                "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "",
            ]),
        ),
        .target(
            name: "WhereTests",
            destinations: destinations,
            product: .unitTests,
            bundleId: "com.stuff.where.tests",
            deploymentTargets: deployment,
            sources: .paths(["//Apple/Apps/Where/Where/Tests/**"]),
            dependencies: [
                .target(name: "Where"),
                .external(name: "CreditKit"),
                .external(name: "Inspector"),
                .external(name: "LifecycleKit"),
                .external(name: "PeriscopeCore"),
                .external(name: "TestHostSupport"),
                .external(name: "WhereCore"),
                .external(name: "WhereCrashReporting"),
                .external(name: "WhereUI"),
            ],
        ),
        .target(
            name: "BroadwayCatalog",
            destinations: destinations,
            product: .app,
            bundleId: "com.stuff.broadway.catalog",
            deploymentTargets: deployment,
            infoPlist: .extendingDefault(with: [
                "UILaunchScreen": .dictionary([:]),
                "UIApplicationSupportsIndirectInputEvents": .boolean(true),
            ]),
            sources: .paths(["//Apple/Shared/Broadway/BroadwayCatalog/Sources/**"]),
            resources: [.glob(pattern: "//Apple/Shared/Broadway/BroadwayCatalog/Resources/**")],
            dependencies: [
                .external(name: "BroadwayUI"),
                .external(name: "SFSafeSymbols"),
            ],
        ),
        .target(
            name: "BroadwayCatalogTests",
            destinations: destinations,
            product: .unitTests,
            bundleId: "com.stuff.broadway.catalog.tests",
            deploymentTargets: deployment,
            sources: .paths(["//Apple/Shared/Broadway/BroadwayCatalog/Tests/**"]),
            dependencies: [
                .target(name: "BroadwayCatalog"),
                .external(name: "TestHostSupport"),
            ],
        ),
    ],
    schemes: whereAudienceSchemes + individualTestSchemes(in: appProject) + [
        .scheme(
            name: "MrReviewServer",
            shared: true,
            buildAction: .buildAction(targets: ["MrReviewServer"]),
            runAction: .runAction(executable: "MrReviewServer"),
        ),
        .scheme(
            name: "MrReview",
            shared: true,
            buildAction: .buildAction(targets: ["MrReview"]),
            runAction: .runAction(executable: "MrReview"),
        ),
        .scheme(
            name: "RegionViewer",
            shared: true,
            buildAction: .buildAction(targets: ["RegionViewer"]),
            runAction: .runAction(executable: "RegionViewer"),
        ),
    ],
)
