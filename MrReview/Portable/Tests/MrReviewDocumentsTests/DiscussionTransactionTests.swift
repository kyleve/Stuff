import Foundation
import MrReviewAPI
@testable import MrReviewDocuments
import Testing

private enum Interruption: CaseIterable {
    case beforeExchange
    case afterExchange
    case directEdit
    case branchSwitch
}

private struct InterruptedWrite {
    let stage: URL
    let journal: URL
    let target: URL
    let original: Data
    let replacement: Data
}

private func interrupt(
    _ fixture: Fixture,
    thread: String,
    at point: Interruption,
) throws -> InterruptedWrite {
    let library = try PlanLibrary(root: fixture.root)
    let transaction = try DiscussionTransaction(library: library, series: fixture.name)
    let directory = try transaction.root.directory("review/threads")
    let file = thread + ".md"
    let original = try directory.read(file, limit: SeriesMap.maxFile)
    var discussion = try DiscussionFile(
        series: fixture.name,
        id: thread,
        isNote: false,
        bytes: original,
    )
    let event = DiscussionEvent(
        id: reviewID(),
        actor: .owner("Owner"),
        timestamp: Date().ISO8601Format(),
        action: .resolve(threadID: thread, expected: thread),
    )
    try discussion.append(event, handler: .batch)
    let replacement = discussion.bytes
    let intent = try DiscussionIntent(
        registration: transaction.registration,
        directoryID: directory.identity(),
        folder: "threads",
        file: file,
        stageID: reviewID(),
        previous: Identity.digest(original),
        replacement: Identity.digest(replacement),
    )
    try transaction.admin.writeNew(intent.stage, bytes: replacement)
    try transaction.admin.writeNew(transaction.journal, bytes: discussionJSON(intent))
    let result = InterruptedWrite(
        stage: library.checkout.git.appendingPathComponent(intent.stage),
        journal: library.checkout.git
            .appendingPathComponent(transaction.journal),
        target: fixture.series
            .appendingPathComponent("review/threads/" + file),
        original: original,
        replacement: replacement,
    )
    if point == .directEdit {
        try Data("keep this edit".utf8).write(to: result.target)
    }
    if point != .beforeExchange {
        try transaction.admin.exchange(
            intent.stage,
            into: directory,
            as: file,
        )
    }
    if point == .branchSwitch {
        try fixture.git("symbolic-ref", "HEAD", "refs/heads/other")
    }
    return result
}

@Test private func reconcilesInterruptedExchangesBeforeReturningAnyReceipt() throws {
    for point in Interruption.allCases {
        try withCheckout { fixture in
            let action = try fixture.post(fixture.target())
            let first = try fixture.apply(action)
            let files = try interrupt(fixture, thread: first.recordID, at: point)
            switch point {
                case .beforeExchange, .afterExchange:
                    #expect(try fixture.apply(action, id: first.eventID).replayed)
                    #expect(try fixture.discussion().threads.first?
                        .resolved == (point == .afterExchange))
                    #expect(!FileManager.default.fileExists(atPath: files.journal.path))
                    #expect(try Data(contentsOf: files.target) ==
                        (point == .afterExchange ? files.replacement : files.original))
                case .directEdit, .branchSwitch:
                    #expect(throws: DiscussionError.self) { try fixture.apply(
                        action,
                        id: first.eventID,
                    ) }
                    #expect(throws: DiscussionError.self) { try fixture.discussion() }
                    #expect(FileManager.default.fileExists(atPath: files.journal.path))
                    #expect(try Data(contentsOf: files.target) == files.replacement)
                    #expect(try Data(contentsOf: files.stage) ==
                        (point == .directEdit ? Data("keep this edit".utf8) : files.original))
            }
        }
    }
}

@Test func checksRevocablePermissionAtInstallAndReplay() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let mutation = try DiscussionMutation(action: fixture.post(fixture.target()))
        func attempt() throws {
            var count = 0
            _ = try library
                .apply(
                    series: fixture.name,
                    mutation: mutation,
                    actor: .owner("Owner"),
                    authorize: {
                        count += 1
                        guard count == 1 else { throw DiscussionError.forbidden("Revoked.") }
                    },
                )
        }
        #expect(throws: DiscussionError.self) { try attempt() }
        #expect(try fixture.discussion().threads.isEmpty)
        try fixture.apply(mutation.action, id: mutation.id)
        #expect(throws: DiscussionError.self) { try attempt() }
        #expect(try fixture.discussion().threads.count == 1)
    }
}

@Test func rejectsSymlinkedDiscussionFoldersWithoutWritingThroughThem() throws {
    try withCheckout { fixture in
        let action = try fixture.post(fixture.target())
        let review = fixture.series.appendingPathComponent("review")
        let outside = fixture.root.appendingPathComponent("outside")
        for url in [review, outside] {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        try FileManager.default.createSymbolicLink(
            at: review.appendingPathComponent("threads"),
            withDestinationURL: outside,
        )
        #expect(throws: (any Error).self) { try fixture.apply(action) }
        #expect(try FileManager.default.contentsOfDirectory(atPath: outside.path).isEmpty)
    }
}
