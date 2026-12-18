import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Testing

private let serverName = "mini.example.ts.net"

@Test func expiryUsesElapsedTimeAndRejectsTheBoundary() throws {
    let start = ContinuousClock.now
    var window = PairingWindow()
    let server = try ReviewServer(address: serverName)
    let first = window.issue(for: server, now: start)
    let request = ReviewPairRequest(code: first.code, deviceName: "Mac")
    let accepted = window.consume(request, on: .tailscale, now: start.advanced(by: .seconds(299)))
    #expect(accepted)
    let replay = window.consume(request, on: .tailscale, now: start.advanced(by: .seconds(299)))
    #expect(!replay)

    let second = window.issue(for: server, now: start)
    let expired = ReviewPairRequest(code: second.code, deviceName: "Mac")
    let late = window.consume(expired, on: .tailscale, now: start.advanced(by: .seconds(300)))
    #expect(!late)
}

@Test func replacementAndFiveFailuresInvalidateThePreviousCodeAcrossDevices() throws {
    let start = ContinuousClock.now
    var window = PairingWindow()
    let server = try ReviewServer(address: serverName)
    let first = window.issue(for: server, now: start)
    let second = window.issue(for: server, now: start)
    let correct = ReviewPairRequest(code: second.code, deviceName: "Mac")
    let wrongRoute = window.consume(correct, on: .local, now: start)
    #expect(!wrongRoute)
    for index in 1 ... 4 {
        let old = ReviewPairRequest(code: first.code, deviceName: "Phone \(index)")
        let replaced = window.consume(old, on: .tailscale, now: start)
        #expect(!replaced)
    }
    let locked = window.consume(correct, on: .tailscale, now: start)
    #expect(!locked)

    let fresh = window.issue(for: server, now: start)
    let wrong = ReviewPairRequest(
        code: fresh.code == "000000" ? "000001" : "000000",
        deviceName: "Mac",
    )
    for _ in 1 ... 4 {
        let wrongCode = window.consume(wrong, on: .tailscale, now: start)
        #expect(!wrongCode)
    }
    let fifth = ReviewPairRequest(code: fresh.code, deviceName: "Mac")
    let accepted = window.consume(fifth, on: .tailscale, now: start)
    #expect(accepted)
}

@Test func legacyBearerCannotDecodeAsAnOwner() throws {
    let legacy = Data(
        #"{"id":"old","tokenHash":"secret","reviewID":null,"canWrite":true,"history":[]}"#
            .utf8,
    )
    #expect(throws: DecodingError.self) {
        try JSONDecoder().decode(DeviceGrant.self, from: legacy)
    }
}
