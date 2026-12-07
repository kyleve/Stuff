import CreditKit
import Foundation
import Testing

struct MrReviewBundleTests {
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
        let routes = try #require(bundle
            .object(forInfoDictionaryKey: "CFBundleURLTypes") as? [[String: Any]])
        #expect(routes.contains { $0["CFBundleURLSchemes"] as? [String] == ["mrreview"] })
        let manifest = try #require(bundle
            .object(forInfoDictionaryKey: "UIApplicationSceneManifest") as? [String: Any])
        #expect(manifest["UIApplicationSupportsMultipleScenes"] as? Bool == true)
    }
}
