import Foundation
import Testing

struct WherePackagingTests {
    @Test(arguments: [
        "Regions/ca-NU/display/full.twkb",
        "Regions/fr/tracking.twkb",
        "Regions/at/display/full.twkb",
        "Regions/us-HI/display/small-main-islands.twkb",
        "Regions/pt/display/medium-wide.twkb",
        "Regions/fr/display/micro.twkb",
    ])
    func shipsRegionGeometryOnceInTheEmbeddedFramework(path: String) throws {
        let app = Bundle.main
        let frameworks = try #require(app.privateFrameworksURL)
        let regionKit =
            try #require(Bundle(url: frameworks.appendingPathComponent("RegionKit.framework")))
        let manifest = regionKit.url(forResource: "regions", withExtension: "json")
        #expect(manifest != nil)

        let expected = try #require(regionKit.resourceURL)
            .appendingPathComponent(path).standardizedFileURL
        let contents = try #require(FileManager.default.enumerator(
            at: app.bundleURL,
            includingPropertiesForKeys: nil,
        ))
        var copies: [URL] = []
        for case let url as URL in contents {
            if url.pathExtension == "xctest" {
                contents.skipDescendants()
            } else if url.path.hasSuffix("/" + path) {
                copies.append(url.standardizedFileURL)
            }
        }
        #expect(copies == [expected])
    }

    @Test func shipsCaptureSDKPrivacyManifest() throws {
        let frameworks = try #require(Bundle.main.privateFrameworksURL)
        let capture =
            try #require(Bundle(url: frameworks.appendingPathComponent("Capture.framework")))
        #expect(capture.bundleIdentifier == "io.bitdrift.Capture")
        let files = try FileManager.default.contentsOfDirectory(atPath: capture.bundlePath)
        #expect(!files.contains("Headers"))
        #expect(!files.contains("Modules"))

        let url = try #require(capture.url(
            forResource: "PrivacyInfo",
            withExtension: "xcprivacy",
        ))
        let manifest = try PropertyListSerialization.propertyList(
            from: Data(contentsOf: url),
            format: nil,
        )
        let entries = try #require(manifest as? [String: Any])
        let accessedAPIs = try #require(entries["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        #expect(accessedAPIs
            .contains {
                $0["NSPrivacyAccessedAPIType"] as? String ==
                    "NSPrivacyAccessedAPICategoryFileTimestamp"
            })
        let collected = try #require(entries["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
        #expect(collected.contains {
            $0["NSPrivacyCollectedDataType"] as? String == "NSPrivacyCollectedDataTypeProductInteraction"
        })
    }
}
