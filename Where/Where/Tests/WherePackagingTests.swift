import Foundation
import Testing

struct WherePackagingTests {
    @Test(arguments: [
        "regions/ca/ca-NU.display.twkb",
        "regions/europe/fr.tracking.twkb",
        "regions/europe/at.both.twkb",
        "region-artwork.bin",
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
            } else if url.lastPathComponent == expected.lastPathComponent {
                copies.append(url.standardizedFileURL)
            }
        }
        #expect(copies == [expected])
    }

    @Test func shipsCaptureSDKPrivacyManifest() throws {
        let url = try #require(Bundle.main.url(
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
    }
}
