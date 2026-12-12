import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import MrReviewServiceStorage
import SwiftData
import Testing

@Test func replacementWaitsForDispatchAndOnlyRetriesTheLastTransition() async throws {
    let fixture = try await CatalogFixture(github: GitHubPulls { _ in Fixture.response() })
    defer { try? FileManager.default.removeItem(at: fixture.root) }
    let library = fixture.library
    let token = fixture.token
    let original = try await library.authorize(token).device
    let observation = DeviceObservation(app: "1.0 (4)", platform: "mac")
    let generation = try await library.negotiate(
        token: token,
        request: .init(device: original),
        observation: observation,
    )
    let replacement = UUID()
    let first = ReviewGenerationRequest(device: original, replacement: replacement)
    _ = try await library.dispatch(token: token, generation: generation, observation: observation) {
        // The library can run another operation while this request awaits an
        // external effect. Replacement must retry after the request returns.
        do {
            _ = try await library.negotiate(token: token, request: first, observation: observation)
            Issue.record("Replaced an active generation")
        } catch Access.unavailable {}
        return ReadResponse(bytes: Data(), type: "application/octet-stream")
    }
    let updated = try await library.negotiate(
        token: token,
        request: first,
        observation: observation,
    )
    #expect(updated.service == generation.service && updated.device == replacement)
    #expect(try await library
        .negotiate(token: token, request: first, observation: observation) == updated)
    let second = ReviewGenerationRequest(device: replacement, replacement: UUID())
    let latest = try await library.negotiate(
        token: token,
        request: second,
        observation: observation,
    )
    for stale in [
        first,
        .init(device: original, replacement: latest.device),
        .init(device: latest.device, replacement: original),
    ] {
        await #expect(throws: StaleGeneration.self) {
            try await library.negotiate(token: token, request: stale, observation: observation)
        }
    }
    await #expect(throws: StaleGeneration.self) {
        try await library.dispatch(token: token, generation: generation, observation: observation) {
            Issue.record("Dispatched an old request")
            throw Access.invalid
        }
    }
    await library.shutdown()
}

@Test func incompatibleReviewBytesCanResetWithoutReadingThemOrLosingTrust() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let installation = Installation(checkout: root, parent: root.appending(path: "private"))
    let lock = try #require(try installation.lock())
    try Installation.secureDirectory(installation.generation)
    let url = installation.store
    let directory = url.appendingPathExtension("snapshots")
    let grant = DeviceGrant(id: "owner", tokenHash: "digest", deviceName: "Phone", pairedAt: .now)
    let registration = Registration(identity: "series", id: "plan")
    let original: UUID
    do {
        let store = try Checkpoints(url: url, checkout: "checkout", createIfMissing: true)
        original = store.service
        var state = store.current
        state.grants = [grant]
        state.revokedTokenHashes = ["revoked"]
        state.registrations = ["series": registration]
        state.inventory.observe([])
        state.progress = ProgressLedger()
        try store.save(state)
    }
    let snapshot = try #require(FileManager.default.contentsOfDirectory(
        at: directory,
        includingPropertiesForKeys: nil,
    ).first)
    try Data("another format".utf8).write(to: snapshot)
    #expect(throws: HostProblem.self) {
        try Checkpoints(url: url, checkout: "checkout")
    }
    #expect(throws: HostProblem.self) {
        try Checkpoints.reset(at: url, checkout: "other", confirm: true, holding: lock)
    }
    _ = try Checkpoints.reset(at: url, checkout: "checkout", confirm: false, holding: lock)
    #expect(FileManager.default.fileExists(atPath: snapshot.path))
    _ = try Checkpoints.reset(at: url, checkout: "checkout", confirm: true, holding: lock)

    // Simulate interruption after the registration commit but before cleanup.
    try Data("retired bytes".utf8).write(to: snapshot)
    let reopened = try Checkpoints(url: url, checkout: "checkout")
    #expect(!FileManager.default.fileExists(atPath: snapshot.path))
    #expect(reopened.service != original)
    #expect(reopened.current.grants == [grant])
    #expect(reopened.current.revokedTokenHashes == ["revoked"])
    #expect(reopened.current.registrations == ["series": registration])
    #expect(reopened.current.progress == nil)
    #expect(reopened.current.inventory.history.isEmpty)
}

@Test func unreadableTrustBlocksResetAndKeepsTheReviewSnapshot() throws {
    let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    let installation = Installation(checkout: root, parent: root.appending(path: "private"))
    let lock = try #require(try installation.lock())
    try Installation.secureDirectory(installation.generation)
    let url = installation.store
    do {
        let store = try Checkpoints(url: url, checkout: "fixture", createIfMissing: true)
        var state = store.current
        state.inventory.observe([])
        try store.save(state)
    }
    let directory = url.appendingPathExtension("snapshots")
    let snapshot = try #require(FileManager.default.contentsOfDirectory(
        at: directory,
        includingPropertiesForKeys: nil,
    ).first)
    let context = try ModelContext(ServiceStorage.makeContainer(url: url))
    let row = try #require(context.fetch(FetchDescriptor<ServiceCheckpoint>()).first)
    let unreadable = Data("unknown registration format".utf8)
    row.state = unreadable
    try context.save()
    #expect(throws: HostProblem.self) {
        try Checkpoints.reset(at: url, checkout: "fixture", confirm: true, holding: lock)
    }
    #expect(throws: HostProblem.self) {
        try Checkpoints(url: url, checkout: "fixture", createIfMissing: true)
    }
    #expect(row.state == unreadable)
    #expect(FileManager.default.fileExists(atPath: snapshot.path))
}
