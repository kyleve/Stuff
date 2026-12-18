import Foundation
import MrReviewAPI
@testable import MrReviewServiceCore
import Testing

@Test func rulesAndAnotherPairedReaderShareTextButStillCheckAccessAndTheExactPin() async throws {
    let host = try await RuleFixture()
    let library = host.library
    let token = host.token
    let target = try await host.read()
    let offer = try await JSONDecoder().decode(
        PairingOffer.self,
        from: library.perform(.pair(local: true)),
    )
    let second = try await library.redeem(
        ReviewPairRequest(code: offer.code, deviceName: "Second reader"),
        on: .local,
    ).token
    _ = try await library.pullRules(target, preview: false, token: token)

    // Make any additional Git read fail deterministically in this fixture.
    // The first text patch was already needed to classify this exact file.
    let source = try await library.pullSource(id: target.id, token: second)
    let files = await library.files(source)
    try FileManager.default.moveItem(
        at: files.git.root,
        to: host.catalog.root.appending(path: "held"),
    )
    let patch = try await library.pullPatch(target, context: 3, token: second)
    #expect(patch.issue == nil)
    #expect(patch.lines.map(\.kind) == [.header, .deletion, .addition])

    let grant = try await library.authorize(second)
    _ = try await library.perform(.revoke(grant.id))
    await #expect(throws: Access.revoked) {
        try await library.pullPatch(target, context: 3, token: second)
    }
    let cancelled = Task {
        withUnsafeCurrentTask { $0?.cancel() }
        return try await library.pullPatch(target, context: 3, token: token)
    }
    await #expect(throws: CancellationError.self) { try await cancelled.value }
    try Data("damaged".utf8).write(to: files.directory.appending(path: target.comparison))
    await #expect(throws: Access.stale) {
        try await library.pullPatch(target, context: 3, token: token)
    }
    await library.shutdown()
}

@Test func onlySuccessfulPatchesCanServeTheSameRequestAgain() throws {
    let hostID = UUID()
    func target(_ registration: UUID, comparison: String, file: String) -> PullRead {
        PullRead(id: Fixture.id, registration: registration, comparison: comparison, fileID: file)
    }
    let original = target(hostID, comparison: "one", file: "a")
    let cache = PullPatchCache()
    #expect(throws: Access.unavailable) {
        try cache.read(original, context: 3) { throw Access.unavailable }
    }
    let unavailable = PullPatch(file: patchFile, lines: [], issue: "Could not read this file")
    #expect(cache.read(original, context: 3) { unavailable }.issue != nil)
    var reads = 0
    func read(_ target: PullRead, context: Int = 3) {
        _ = cache.read(target, context: context) {
            reads += 1
            return PullPatch(file: patchFile, lines: [], issue: nil)
        }
    }
    read(original)
    read(original)
    #expect(reads == 1)
    read(original, context: 10)
    read(target(UUID(), comparison: "one", file: "a"))
    read(target(hostID, comparison: "two", file: "a"))
    read(target(hostID, comparison: "one", file: "b"))
    #expect(reads == 5)
}

private let patchFile = PullFile(
    id: "a",
    status: "M",
    old: nil,
    new: nil,
    additions: 0,
    deletions: 0,
)

@Test func patchesEvictTheLeastRecentlyUsedEntryAtEitherLimitAndSkipOversizeResults() throws {
    let target = PullRead(id: Fixture.id, registration: UUID(), comparison: "one", fileID: "a")
    let patch = PullPatch(file: patchFile, lines: [], issue: nil)
    let bytes = try JSONEncoder().encode(patch).count
    for cache in [
        PullPatchCache(limit: 2, byteLimit: 100 * bytes),
        PullPatchCache(limit: 100, byteLimit: 2 * bytes),
    ] {
        var loads = [Int]()
        for context in [1, 2, 1, 3, 1, 2] {
            _ = cache.read(target, context: context) {
                loads.append(context)
                return patch
            }
        }
        #expect(loads == [1, 2, 3, 2])
    }
    let small = PullPatchCache(limit: 2, byteLimit: bytes - 1)
    var count = 0
    for _ in 0 ..< 2 {
        _ = small.read(target, context: 3) {
            count += 1
            return patch
        }
    }
    #expect(count == 2)
}

@Test func overlappingWarmAndReadUseOneCacheEntry() throws {
    let cache = PullPatchCache(limit: 2)
    let target = PullRead(id: Fixture.id, registration: UUID(), comparison: "one", fileID: "a")
    let patch = PullPatch(file: patchFile, lines: [], issue: nil)
    _ = cache.read(target, context: 10) { patch }
    _ = cache.read(target, context: 3) {
        // Finish a reader's miss before the speculative load returns.
        cache.read(target, context: 3) { patch }
    }
    // A duplicate entry would evict the expanded patch.
    #expect(try cache.read(target, context: 10) { throw Access.missing } == patch)
}
