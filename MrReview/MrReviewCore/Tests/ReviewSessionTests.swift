import Foundation
import MrReviewAPI
@testable import MrReviewCore
import Testing

struct ReviewSessionTests {
    @Test func pairingRejectsNonLoopbackAndEmbeddedCredentials() throws {
        for endpoint in [
            "https://other.example:8787",
            "http://127.0.0.1:8787",
            "https://test@127.0.0.1:8787",
        ] {
            let value = try ReviewPairing(
                endpoint: #require(URL(string: endpoint)),
                fingerprint: String(repeating: "a", count: 64),
                token: String(repeating: "b", count: 64),
            )
            let text = try String(decoding: JSONEncoder().encode(value), as: UTF8.self)
            #expect(throws: ReviewClientError.invalidPairing) { try ReviewPairing.parse(text) }
        }
    }
}
