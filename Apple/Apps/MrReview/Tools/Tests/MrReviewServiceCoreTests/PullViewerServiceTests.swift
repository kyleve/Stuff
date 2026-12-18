import Foundation
import MrReviewAPI
import MrReviewDocuments
@testable import MrReviewServiceCore
import Testing

@Test func viewerResolvesOnlyAnEnabledTargetAndHonorsTheTemporarySetting() async throws {
    let host = try await RuleFixture()
    let folder = "Where/Specifications/Example"
    let path = folder + "/Example.tla"
    try FileManager.default.createDirectory(
        at: host.git.tree.checkout.appending(path: folder),
        withIntermediateDirectories: true,
    )
    try host.git.write(path, "---- MODULE Example ----\nInit == TRUE\n====\n")
    let head = try host.git.commit("refs/pull/2/head")
    host.snapshot.value.withLock { $0.head = head }
    let read = try await host.read(path)
    let pin = PullDestination(
        id: read.id,
        registration: read.registration,
        comparison: read.comparison,
        fileID: nil,
        side: nil,
        lines: nil,
    )
    let library = host.library
    let token = host.token
    #expect(try await library.pullViewers(pin, preview: false, token: token).targets.isEmpty)
    try await library.setProtocolViewer(pin, enabled: true, token: token)
    let enabled = try await library.pullViewers(pin, preview: false, token: token)
    #expect(enabled.protocolOverride)
    let target = try #require(enabled.targets.first { $0.path == path && $0.kind == .file })
    let view = try await library.pullViewer(pin, targetID: target.id, preview: false, token: token)
    #expect(view.comparison == pin.comparison)
    #expect(view.target == target)
    #expect(view.new?.revision == head)
    #expect(view.sources.contains { $0.side == .new && $0.fileID == read.fileID })
    await #expect(throws: (any Error).self) {
        try await library.pullViewer(pin, targetID: target.id, preview: false, token: "unpaired")
    }
    try await library.setProtocolViewer(pin, enabled: false, token: token)
    await #expect(throws: Access.missing) {
        try await library.pullViewer(pin, targetID: target.id, preview: false, token: token)
    }
}

/// An optional acceptance check reads the two immutable objects in a full Stuff
/// checkout. CI also exercises discovery, source mapping and playback on small fixtures.
@Test(.enabled(if: ProcessInfo.processInfo.environment["MR_REVIEW_TEST_OBJECTS"] != nil))
func trackingReconciliationMigrationShowsBothSourcesAndSixCases() throws {
    let environment = ProcessInfo.processInfo.environment
    let root = try #require(environment["MR_REVIEW_TEST_OBJECTS"])
    let git = PullGit(root: URL(filePath: root), repository: "kyleve/Stuff")
    let old = "4a3b56beeb489bdc2f85ae45921464be0f4010fb"
    let new = "3f22b9e022e53678fb06e8b6d49039cf1c4cd27f"
    let folder = "Where/Specifications/TrackingReconciliation"
    let diff = try git.manifest(id: "migration", base: old, mergeBase: old, head: new)
    var rules = RuleTree(git: git, commit: old)
    let index = ProtocolViewers
        .discover(diff: diff, temporaryProtocolRules: true) { try rules.read($0) }
    let target = try #require(index.targets.first { $0.kind == .folder && $0.path == folder })
    let manifest = try ProtocolViewers.manifest(target: target, diff: diff) { side, path in
        try git.optionalBlob(commit: side == .old ? old : new, path: path, limit: 256 * 1024)
    }
    #expect(manifest.old?.cases.count == 6)
    #expect(manifest.new?.cases.count == 6)
    for side in [PullSide.old, .new] {
        #expect(manifest.sources
            .contains { $0.side == side && $0.fileID == nil && $0.path.hasSuffix("/Broken.cfg") })
        #expect(manifest.sources.contains { $0.side == side && $0.fileID != nil &&
                $0.lines?.contains(side == .old ? 105 : 109) == true && $0.text
                .contains("taskPhase")
        })
    }
}
