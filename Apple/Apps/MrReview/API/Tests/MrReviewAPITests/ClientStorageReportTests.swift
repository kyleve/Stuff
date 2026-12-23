import Foundation
import MrReviewAPI
import Testing

struct ClientStorageReportTests {
    @Test func storageUploadContainsOnlyTheSelectedCounters() throws {
        let fixture = """
        {"appBuild":51,"cacheLimitBytes":33554432,
         "discussions":{"bytes":5,"count":1},"history":{"bytes":7,"count":1},
         "plans":{"bytes":9,"count":2},"pulls":{"bytes":11,"count":3},
         "figures":{"bytes":13,"count":4},"retained":{"bytes":17,"count":6}}
        """
        func decode(_ json: String) throws -> ClientStorageReport {
            try JSONDecoder().decode(ClientStorageReport.self, from: Data(json.utf8))
        }
        let report = try decode(fixture)
        #expect(report.isValid)
        #expect(report.cacheBytes == 45)
        #expect(report.storeBytes == nil)
        let encoded = try JSONEncoder().encode(report)
        let object = try JSONSerialization.jsonObject(with: encoded) as? NSDictionary
        #expect(try object == JSONSerialization
            .jsonObject(with: Data(fixture.utf8)) as? NSDictionary)
        for invalid in ["-1", String(Int.max)] {
            let untrusted = try decode(fixture.replacingOccurrences(of: "13", with: invalid))
            #expect(!untrusted.isValid)
        }
    }
}
