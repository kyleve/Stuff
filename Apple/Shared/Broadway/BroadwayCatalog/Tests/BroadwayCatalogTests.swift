import Foundation
import Testing

struct BroadwayCatalogTests {
    @Test func catalogHostSupportsIPhoneAndIPad() throws {
        let host = Bundle.main
        #expect(host.bundleIdentifier == "com.stuff.broadway.catalog")
        let families = try #require(host.object(forInfoDictionaryKey: "UIDeviceFamily") as? [Int])
        #expect(Set(families) == [1, 2])
    }
}
