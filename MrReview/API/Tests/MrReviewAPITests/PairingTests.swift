import Foundation
import MrReviewAPI
import Testing

@Test func normalizesServeNamesAndPreservesLoopbackTrustThroughStorage() throws {
    let remote = try ReviewServer(address: "HTTPS://My-Mini.Example.ts.net:443/")
    #expect(remote.address == "my-mini.example.ts.net")
    #expect(remote.endpoint.absoluteString == "https://my-mini.example.ts.net")
    #expect(remote.fingerprint == nil)
    let pin = String(repeating: "a1", count: 32)
    let local = try ReviewServer(address: "https://127.0.0.1:8787#" + pin)
    #expect(local.endpoint.absoluteString == "https://127.0.0.1:8787")
    #expect(local.fingerprint == pin)
    for server in [local, remote] {
        let bytes = try JSONEncoder().encode(server)
        #expect(try JSONDecoder().decode(ReviewServer.self, from: bytes) == server)
        #expect(try ReviewServer(endpoint: server.endpoint, fingerprint: server.fingerprint) ==
            server)
    }
}

@Test(arguments: [
    "127.0.0.1:8787",
    "https://127.0.0.1:8787",
    "https://127.0.0.1:8787#abcd",
    "http://mini.example.ts.net",
    "https://user@mini.example.ts.net",
    "mini.example.ts.net:8080",
    "mini.example.ts.net/other",
    "mini.example.ts.net?query",
    "mini.example.ts.net#secret",
    "mini.example.ts.net.evil",
    "mini..ts.net",
    "-mini.example.ts.net",
    "mini-.example.ts.net",
    "mini.example.ts.net.",
    "mini.example.ts%2enet",
    "míní.example.ts.net",
    "mini.local",
    String(repeating: "a", count: 64) + ".example.ts.net",
])
func rejectsAmbiguousServersEvenFromStorage(_ address: String) throws {
    let bytes = try JSONEncoder().encode(address)
    #expect(throws: ReviewServer.InvalidAddress.self) {
        try JSONDecoder().decode(ReviewServer.self, from: bytes)
    }
}

@Test func rejectsCrossedTrustModesAndLegacyCredentials() throws {
    let pin = String(repeating: "01", count: 32)
    let remote = try #require(URL(string: "https://mini.example.ts.net"))
    let local = try #require(URL(string: "https://127.0.0.1:8787#" + pin))
    #expect(throws: ReviewServer.InvalidAddress.self) { try ReviewServer(
        endpoint: remote,
        fingerprint: pin,
    ) }
    #expect(throws: ReviewServer.InvalidAddress.self) { try ReviewServer(endpoint: local) }
    let old = Data(
        #"{"endpoint":"https://127.0.0.1:8787","fingerprint":"pin","token":"old","canWrite":true}"#
            .utf8,
    )
    #expect(throws: DecodingError.self) { try JSONDecoder().decode(ReviewPairing.self, from: old) }
}

@Test func requiresSixASCIIDigitsAndASinglePrintableDeviceName() {
    #expect(ReviewPairRequest(code: "001234", deviceName: "Jo’s laptop").isValid)
    for code in ["", "12345", "1234567", "12345 ", "１２３４５６", "1e0002"] {
        #expect(!ReviewPairRequest(code: code, deviceName: "Laptop").isValid)
    }
    for name in [
        " ",
        "a\nb",
        "a\u{1b}b",
        "a\u{202e}b",
        "a\u{2028}b",
        String(repeating: "é", count: 41),
    ] {
        #expect(!ReviewPairRequest(code: "001234", deviceName: name).isValid)
    }
}

@Test func anOlderPairingCannotAcquireFreshStoreIdentitiesByDecoding() {
    let old = Data(#"{"server":"mini.example.ts.net","token":"old"}"#.utf8)
    #expect(throws: DecodingError.self) {
        try JSONDecoder().decode(ReviewPairing.self, from: old)
    }
    #expect(throws: DecodingError.self) {
        try JSONDecoder().decode(ReviewPairReceipt.self, from: old)
    }
}

@Test func onlyOrderRecognizedAPIVersionsForUpgradeAdvice() {
    #expect(ReviewBuild.number(ReviewBuild.id) != nil)
    #expect(ReviewBuild.number("mr-review-0011") == 11)
    #expect(ReviewBuild.number("mr-review-10000") == 10000)
    for other in [
        "0011",
        "mr-review-+011",
        "mr-review-١٢٣٤",
        "mr-review-11",
        "mr-review-00011",
        "mr-review-0011 beta",
    ] {
        #expect(ReviewBuild.number(other) == nil)
    }
}
