import CreditKit
import Foundation
import MrReviewCore
import Testing

struct MrReviewBundleTests {
    #if os(iOS) && !targetEnvironment(macCatalyst)
        @Test func compiledIconsMatchThePicker() throws {
            let icons = try #require(Bundle.main
                .object(forInfoDictionaryKey: "CFBundleIcons") as? [String: Any])
            let primary = try #require(icons["CFBundlePrimaryIcon"] as? [String: Any])
            let alternates = try #require(icons["CFBundleAlternateIcons"] as? [String: Any])
            #expect(primary["CFBundleIconName"] as? String == "Dapper")
            #expect(Set(alternates.keys) == ["Original", "Editor"])
        }

        @Test func localBuildIdentifiesItsInstallerChannel() throws {
            let info = try #require(Bundle.main.infoDictionary)
            #expect(info["InstallerAppID"] as? String == "mrreview")
            #expect(info["InstallerFeedURL"] as? String ==
                "https://kyleve.github.io/Stuff/updates.json")
            #expect(info["InstallerRepositoryURL"] as? String == "https://github.com/kyleve/Stuff")
            #expect(info["InstallerChannel"] as? String == "local")
            #expect(info["InstallerRun"] as? String == "unknown")
            #expect(info["InstallerAttempt"] as? String == "unknown")
        }
    #endif

    @Test func appBundleHasCreditsAndReviewScenes() throws {
        let bundle = Bundle.main
        #if os(iOS) && !targetEnvironment(macCatalyst)
            #expect(bundle.url(
                forResource: "MrReviewUpdates",
                withExtension: "bundle",
                subdirectory: "PlugIns",
            ) == nil)
            #expect(bundle.object(forInfoDictionaryKey: "SUFeedURL") == nil)
        #endif
        let report = try AttributionManifest.load(from: bundle, resource: "attribution")
        #expect(!report.credits.isEmpty)
        #expect(try ReviewCredits.bundled.get() == report)
        #expect(report.credits.allSatisfy { !$0.license.text.isEmpty })
        let routes = try #require(bundle
            .object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]])
        #expect(routes.contains { $0["CFBundleURLSchemes"] as? [String] == ["mrreview"] })
        let manifest = try #require(bundle
            .object(forInfoDictionaryKey: "UIApplicationSceneManifest") as? [String: Any])
        #expect(manifest["UIApplicationSupportsMultipleScenes"] as? Bool == true)
    }
}
