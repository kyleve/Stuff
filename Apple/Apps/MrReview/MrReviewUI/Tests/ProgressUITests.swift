import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct ProgressUITests {
    @Test(arguments: [true, false])
    func retryFailedInventoryOnceEvenIfLedgerIsUnchanged(lateFailure: Bool) {
        let first = UUID(), reconnect = UUID()
        var recovery = ProgressRecovery()
        if lateFailure {
            recovery.synchronized(reconnect)
        }
        recovery.complete(
            error: URLError(.cannotConnectToHost),
            startedAfter: first,
            latest: lateFailure ? reconnect : first,
        )
        if !lateFailure {
            #expect(recovery.retry == nil)
            recovery.synchronized(reconnect)
        }
        #expect(recovery.retry == reconnect)
        recovery.complete(error: nil, startedAfter: reconnect, latest: reconnect)
        #expect(recovery.problem == nil)
        recovery.synchronized(UUID())
        #expect(recovery.retry == reconnect)
    }

    @Test func repeatedOutageWaitsForAnotherSyncAndDenialsDoNotRetry() {
        let first = UUID(), second = UUID(), third = UUID()
        var recovery = ProgressRecovery()
        let offline = URLError(.networkConnectionLost)
        recovery.complete(error: offline, startedAfter: first, latest: second)
        recovery.complete(error: offline, startedAfter: second, latest: second)
        #expect(recovery.retry == second)
        recovery.synchronized(third)
        #expect(recovery.retry == third)
        recovery.complete(
            error: URLError(.serverCertificateUntrusted),
            startedAfter: third,
            latest: UUID(),
        )
        recovery.synchronized(UUID())
        #expect(recovery.retry == third)
        #expect((recovery.problem as? URLError)?.code == .serverCertificateUntrusted)
    }

    @Test func lateResumeCannotOverrideManualMovementEvenIfRefreshRestarts() {
        let model = ProgressUI()
        let opening = UUID()
        model.beginResume(opening)
        model.cancelMovement()
        model.beginResume(opening)
        #expect(!model.consumeResume(opening))

        let explicit = UUID()
        model.beginResume(explicit)
        #expect(!model.consumeResume(opening))
        #expect(model.consumeResume(explicit))
        #expect(!model.consumeResume(explicit))
    }

    @Test func movementDuringTheComparisonReadCancelsThePendingProgressJump() throws {
        let model = ProgressUI()
        let request = PullOpenRequest(intent: .resume(model.requestResume()))
        model.cancelMovement()
        let delayed = try #require(request.resume)
        #expect(delayed.cancelled)
        model.beginResume(delayed.id)
        #expect(!model.consumeResume(delayed.id))
        let next = model.requestResume()
        model.beginResume(next.id)
        #expect(model.consumeResume(next.id))
    }

    @Test func summaryOnlyOffersTheVisibleFirstFileWhileSettled() {
        let example = PullRuleExample()
        let reader = PullReader(example.review)
        let header = PullPosition(file: example.file.id)
        let summary = PullPosition(file: "")
        reader.visibility(.leading, of: summary)
        #expect(reader.summaryFile == nil)
        reader.visibility(.visible, of: header)
        #expect(reader.summaryFile == example.file.id)
        #expect(reader.place == nil)
        reader.scroll = .init(position: header)
        #expect(reader.summaryFile == nil)
        reader.scroll = nil
        reader.visibility(.outside, of: summary)
        #expect(reader.summaryFile == nil)
        reader.visibility(.leading, of: summary)
        reader.visibility(.outside, of: header)
        #expect(reader.summaryFile == nil)
    }

    @Test func movingTheBookmarkReusesTheFileIndexUntilReviewStateChanges() throws {
        let source = ProgressReview.pull(PullReader(PullRuleExample().review).destination())
        let snapshot = SuspendedDecision(source: source).snapshot
        let file = snapshot.files[0]
        let index = ProgressIndex()
        func read(
            _ value: ProgressSnapshot?,
            pending: [ProgressWrite] = [],
            problems: [UUID: String] = [:],
        ) -> LocalProgress? {
            index.read(
                value,
                pending: pending,
                problems: problems,
                uncertain: [],
                accepted: [],
                paths: [:],
            )
        }
        let first = try #require(read(snapshot))
        let moved = ProgressSnapshot(
            review: source,
            version: UUID(),
            current: true,
            files: snapshot.files,
        )
        let bookmark = ProgressWrite(target: file.target, action: .bookmark(source, sequence: 1))
        #expect(read(moved, pending: [bookmark]) === first)
        #expect(first.scrollTarget(file.id) == file.target)
        let historical = ProgressSnapshot(
            review: source,
            version: UUID(),
            current: false,
            files: snapshot.files,
        )
        #expect(read(historical)?.scrollTarget(file.id) == nil)
        #expect(read(moved)?.scrollTarget(file.id) == file.target)

        let mark = ProgressWrite(target: file.target, action: .review)
        let queued = try #require(read(moved, pending: [mark]))
        #expect(queued.waiting(file.id))
        #expect(queued.scrollTarget(file.id) == nil)
        #expect(!first.waiting(file.id))
        let failed = try #require(read(moved, pending: [mark], problems: [mark.id: "Changed"]))
        #expect(failed.needsAttention(file.id))
        #expect(!failed.waiting(file.id))
        #expect(failed.scrollTarget(file.id) == nil)

        let updated = ProgressSnapshot(
            review: source,
            version: UUID(),
            current: true,
            files: Array(snapshot.files.dropFirst()),
        )
        _ = read(snapshot)
        let latest = try #require(read(updated))
        #expect(latest.file(file.id) == nil)
        #expect(read(nil) == nil)
    }

    @Test func footerDescribesTheWholeDecision() {
        #expect(ReviewBarState.scope(page: true, folded: 1) == "Whole page · 1 folded block")
        #expect(ReviewBarState.scope(page: false, folded: 2) == "Whole file · 2 folded lines")
        #expect(ReviewBarState.scope(page: false, folded: nil).contains("hidden"))
        #expect(ReviewBarState.scope(page: true, folded: 0) == "Whole page")
    }

    @Test func nextUsesOriginalOrderAndWrapsAcrossSkippedFiles() {
        let source = ProgressReview.pull(PullReader(PullRuleExample().review).destination())
        func file(_ path: String, _ state: ProgressState, changed: Bool = false) -> ProgressFile {
            .init(
                path: path,
                target: .init(review: source, fileID: path, fingerprint: path, generation: UUID()),
                state: state,
                changed: changed,
            )
        }
        let files = [
            file("a", .remaining, changed: true),
            file("b", .skipped),
            file("c", .remaining),
            file("d", .reviewed),
        ]
        let snapshot = ProgressSnapshot(
            review: source,
            version: UUID(),
            current: true,
            files: files,
        )
        let local = LocalProgress(
            snapshot: snapshot,
            pending: [.init(target: files[3].target, action: .reset)],
            problems: [:],
            uncertain: [],
            accepted: [],
            paths: [:],
        )
        #expect(local.barSummary == "0 of 4 files reviewed")
        #expect(snapshot.remaining.map(\.id) == ["a", "c"])
        #expect(snapshot.next(after: "a")?.file.id == "c")
        #expect(snapshot.next(after: "c")?.wrap == true)
        #expect(snapshot.next(after: "c")?.file.id == "a")
        #expect(snapshot.status("a")?.contains("Changed") == true)
        #expect(files[0].decisionTitle(page: false, folded: 6).contains("6 folded lines"))
    }

    @Test func resumeOnlyRestoresAnUnchangedFileInTheRightOrder() {
        let current = PullReader(PullRuleExample().review).destination()
        let source = ProgressReview.pull(current)
        let old = ProgressReview.pull(.init(
            id: current.id,
            registration: current.registration,
            comparison: "before",
            fileID: "b",
            side: .new,
            lines: 5 ... 5,
        ))
        func file(_ id: String) -> ProgressFile {
            .init(
                path: id,
                target: .init(review: source, fileID: id, fingerprint: id, generation: UUID()),
                state: .remaining,
            )
        }
        let a = file("a"), b = file("b")
        let snapshot = ProgressSnapshot(
            review: source,
            version: UUID(),
            current: true,
            files: [a, b],
        )
        func last(_ location: ProgressReview, _ restored: String?) -> ProgressBookmark {
            .init(
                deviceID: "phone",
                deviceName: "Phone",
                currentDevice: true,
                location: location,
                target: b.target,
                sequence: 1,
                saved: .now,
                restoredFileID: restored,
            )
        }
        #expect(snapshot.resume(from: last(source, "b")) == .place("b", source))
        #expect(snapshot.resume(from: last(old, "b")) == .remaining(a))
        let onlyB = ProgressSnapshot(review: source, version: UUID(), current: true, files: [b])
        #expect(onlyB.resume(from: last(old, "b")) == .place("b", old))
        #expect(onlyB.resume(from: last(old, nil)) == .remaining(b))
    }

    @Test func openingAndRelayingOutAPlanDoNotReplaceItsSavedSection() {
        let top = ProgressReview.plan(.init(reviewID: "plan", pageID: "first"))
        var window = ReadingPosition()
        #expect(!window.shouldSave(top))
        window.moved = true
        #expect(window.shouldSave(top))
        window.saved = top
        #expect(!window.shouldSave(top))
        #expect(!ReadingPosition().shouldSave(top))
    }

    @Test func resumeUsesTheLatestDeviceLineIncludingASaveStillInFlight() {
        let reader = PullReader(PullRuleExample().review)
        let source = ProgressReview.pull(reader.destination())
        let file = reader.review.diff.files[0].id
        let target = ProgressTarget(
            review: source,
            fileID: file,
            fingerprint: "same",
            generation: UUID(),
        )
        func line(_ n: Int) -> ProgressReview {
            .pull(reader.destination(
                file,
                side: .new,
                lines: n ... n,
            ))
        }
        func snapshot(_ n: Int) -> ProgressSnapshot {
            .init(
                review: source,
                version: UUID(),
                current: true,
                files: [.init(path: file, target: target, state: .remaining)],
                bookmarks: [
                    .init(
                        deviceID: "mac",
                        deviceName: "Mac",
                        currentDevice: true,
                        location: line(n),
                        target: target,
                        sequence: Int64(n),
                        saved: .now,
                        restoredFileID: file,
                    ),
                ],
            )
        }
        let original = snapshot(10)
        let newer = snapshot(100)
        let write = ProgressWrite(target: target, action: .bookmark(line(100), sequence: 100))
        #expect(original.resume(from: original.resumeBookmark(pending: [], issues: [:])) == .place(
            file,
            line(10),
        ))
        #expect(original
            .resume(from: original.resumeBookmark(pending: [write], issues: [:])) == .place(
                file,
                line(100),
            ))
        #expect(newer.resume(from: newer.resumeBookmark(pending: [], issues: [:])) == .place(
            file,
            line(100),
        ))
        #expect(original.resumeBookmark(pending: [write], issues: [write.id: "Rejected"])?
            .location == line(10))
        let prior = reader.navigationID
        reader.resume(file, line(100))
        #expect(reader.navigationID != prior)
    }

    @Test func aSplitReplacementCountsBothFoldedLinesAndResumesOnTheRequestedSide() {
        let example = PullRuleExample()
        let reader = example.reader()
        reader.setSplit(true)
        #expect(reader.foldedLines(example.file.id) == 2)
        let original = reader.destination(example.file.id, side: .new, lines: 9 ... 9)
        reader.resume(example.file.id, .pull(original))
        #expect(reader.target == original)
        #expect(reader.section(example.file.id)?.projection?.rows
            .contains { $0.selected && $0.omitted == 0 } == true)
    }
}

@MainActor private final class SuspendedDecision: DecisionWriter {
    var generation = UUID()
    var snapshot: ProgressSnapshot
    private(set) var pending = [ProgressWrite]()
    private var release: CheckedContinuation<Void, Never>?
    private var ready: CheckedContinuation<Void, Never>?

    init(source: ProgressReview) {
        let files = ["a", "b", "c", "d"].map { id in
            ProgressFile(
                path: id,
                target: .init(
                    review: source,
                    fileID: id,
                    fingerprint: id,
                    generation: UUID(),
                ),
                state: id == "c" ? .reviewed : .remaining,
            )
        }
        snapshot = .init(review: source, version: UUID(), current: true, files: files)
    }

    func queueDecision(_ write: ProgressWrite) async throws -> UUID {
        await withCheckedContinuation {
            release = $0
            ready?.resume()
            ready = nil
        }
        pending.append(write)
        return write.id
    }

    func compare(_: ProgressTarget) async throws -> ProgressComparison {
        throw URLError(.notConnectedToInternet)
    }

    func wait() async {
        if release == nil {
            await withCheckedContinuation { ready = $0 }
        }
    }

    func finish() {
        release?.resume(); release = nil
    }

    func localProgress(_ review: ProgressReview) -> LocalProgress? {
        guard snapshot.review == review else { return nil }
        return .init(
            snapshot: snapshot,
            pending: pending,
            problems: [:],
            uncertain: [],
            accepted: [],
            paths: [:],
        )
    }
}

@MainActor
struct DecisionMovementTests {
    private let plan = ProgressReview.plan(.init(reviewID: "plan", pageID: "a", digest: "draft"))

    @Test(arguments: [true, false])
    func confirmationBindsUndoToTheExactMark(code: Bool) throws {
        let source: ProgressReview = code ?
            .pull(PullReader(PullRuleExample().review).destination()) : plan
        let original = SuspendedDecision(source: source).snapshot.files[0].target
        let mark = ProgressWrite(target: original, action: code ? .review : .skip)
        var confirmation = try #require(DecisionConfirmation(mark))
        let receipt = ProgressReceipt(id: mark.id, applied: true, version: UUID())
        let confirmed = ProgressTarget(
            review: source,
            fileID: original.fileID,
            fingerprint: original.fingerprint,
            generation: UUID(),
        )

        func status(
            _ target: ProgressTarget,
            _ response: ProgressReceipt?,
            _ version: UUID,
            pending: [ProgressWrite] = [],
        ) -> DecisionConfirmation.Status {
            let file = ProgressFile(
                path: "a",
                target: target,
                state: code ? .reviewed : .skipped,
            )
            let snapshot = ProgressSnapshot(
                review: source,
                version: version,
                current: true,
                files: [file],
                undo: target,
            )
            let local = LocalProgress(
                snapshot: snapshot,
                pending: pending,
                problems: [:],
                uncertain: [],
                accepted: [],
                paths: [:],
            )
            return confirmation.status(receipt: response, snapshot: snapshot, local: local)
        }

        // An identical result can come from another device while we are offline.
        #expect(status(confirmed, nil, receipt.version) == .dismiss)
        let other = ProgressReceipt(id: UUID(), applied: true, version: receipt.version)
        #expect(status(confirmed, other, receipt.version) == .dismiss)
        #expect(status(confirmed, receipt, UUID()) == .show(mark.id, nil))
        #expect(status(confirmed, receipt, receipt.version) == .show(mark.id, confirmed))

        // A bookmark may change the version after we offer Undo. A second
        // decision on the same bytes must invalidate that original offer.
        confirmation.offered = confirmed
        #expect(status(confirmed, receipt, UUID()) == .show(mark.id, confirmed))
        let reset = ProgressWrite(target: confirmed, action: .reset)
        #expect(status(confirmed, receipt, receipt.version, pending: [reset]) == .dismiss)
        let newer = ProgressTarget(
            review: source,
            fileID: original.fileID,
            fingerprint: original.fingerprint,
            generation: UUID(),
        )
        #expect(status(newer, receipt, UUID()) == .dismiss)
    }

    private func scrolling(_ draftIssue: @escaping () -> String? = { nil }) -> DecisionOrigin {
        DecisionOrigin(
            position: {
                Issue.record("Scrolling tried to capture a jump")
                return .pull(UUID(), nil, [:], [], false)
            },
            draftIssue: draftIssue,
            available: { _ in
                Issue.record("Scrolling tried to open the next file")
                return false
            },
        )
    }

    @Test(.timeLimit(.minutes(1)))
    func scrollingPreservesDecisionOrderWithoutNavigatingOrReplaying() async throws {
        let source = ProgressReview.pull(PullReader(PullRuleExample().review).destination())
        let writer = SuspendedDecision(source: source)
        let window = ProgressUI()
        let first = writer.snapshot.files[0].target, second = writer.snapshot.files[1].target
        let generation = writer.generation
        func save(_ target: ProgressTarget) -> Task<Void, Never>? {
            window.reviewScrolledFile(
                writer,
                target: target,
                generation: generation,
                origin: scrolling(),
            )
        }
        let a = try #require(save(first))
        await writer.wait()
        #expect(save(first) == nil)
        let b = try #require(save(second))
        window.visible = true
        window.cancelMovement()
        writer.finish()
        await a.value
        await writer.wait()
        writer.finish()
        await b.value
        window.visible = false
        await save(first)?.value
        #expect(writer.pending.map(\.target) == [first, second])
        #expect(writer.pending
            .allSatisfy { $0.action == .review && window.reviewedByScrolling($0) })
        #expect(!window.reviewedByScrolling(.init(target: first, action: .review)))
        #expect(window.scrollSaves.isEmpty && !window.writing)
        #expect(window.preparing == nil && window.wrap == nil && !window.atEnd)
        #expect(window.notice == nil)
        #expect(window.confirmation == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func manualDecisionFollowsPendingScrollSavesInReadingOrder() async throws {
        let writer =
            SuspendedDecision(source: .pull(PullReader(PullRuleExample().review).destination()))
        let window = ProgressUI()
        let files = writer.snapshot.files
        let first = try #require(window.reviewScrolledFile(
            writer,
            target: files[0].target,
            generation: writer.generation,
            origin: scrolling(),
        ))
        await writer.wait()
        let second = try #require(window.reviewScrolledFile(
            writer,
            target: files[1].target,
            generation: writer.generation,
            origin: scrolling(),
        ))
        let navigation = UUID()
        let manual = try #require(window.mark(
            writer,
            write: .init(target: files[3].target, action: .skip),
            origin: .init(
                position: { .pull(navigation, nil, [:], [], false) },
                draftIssue: { nil },
                available: { _ in true },
            ),
        ) { _, _ in Issue.record("Nothing remains after the last file") })
        for task in [first, second, manual] {
            await writer.wait()
            writer.finish()
            await task.value
        }
        #expect(writer.pending.map { $0.target.fileID } == ["a", "b", "d"])
        #expect(window.atEnd)
    }

    @Test(.timeLimit(.minutes(1)))
    func scrollingRechecksTheFileAndReaderBeforeSaving() async throws {
        let source = ProgressReview.pull(PullReader(PullRuleExample().review).destination())
        let writer = SuspendedDecision(source: source)
        let window = ProgressUI()
        let first = writer.snapshot.files[0].target, second = writer.snapshot.files[1].target
        let generation = writer.generation
        var issue: String?
        func save(_ target: ProgressTarget) -> Task<Void, Never>? {
            window.reviewScrolledFile(
                writer,
                target: target,
                generation: generation,
                origin: scrolling { issue },
            )
        }
        #expect(writer.localProgress(source)?.scrollTarget("c") == nil)
        #expect(SuspendedDecision(source: plan).localProgress(plan)?.scrollTarget("a") == nil)
        window.visible = true
        #expect(save(first) == nil)
        window.visible = false
        issue = "Saving reply"
        #expect(save(first) == nil)
        issue = nil
        let a = try #require(save(first))
        await writer.wait()
        let b = try #require(save(second))
        writer.snapshot = SuspendedDecision(source: source).snapshot
        writer.finish()
        await a.value
        await b.value
        #expect(writer.pending.map(\.target) == [first])
        writer.generation = UUID()
        #expect(save(writer.snapshot.files[1].target) == nil)
    }

    @Test(.timeLimit(.minutes(1)), arguments: [false, true])
    func movesOnceFromDecidedItemAndOffersWrapAcrossPendingWork(code: Bool) async throws {
        let source: ProgressReview = code ?
            .pull(PullReader(PullRuleExample().review).destination()) : plan
        let writer = SuspendedDecision(source: source)
        let firstWindow = ProgressUI(), sibling = ProgressUI()
        let navigation = UUID()
        let origin = DecisionOrigin(
            position: { .plan(navigation, .init(page: "a", block: nil), nil, nil, false) },
            draftIssue: { nil },
            available: { _ in true },
        )
        var visits = [String]()
        func decide(_ index: Int, _ action: ProgressAction) async throws {
            let task = try #require(firstWindow.mark(
                writer,
                write: .init(
                    target: writer.snapshot.files[index]
                        .target,
                    action: action,
                ),
                origin: origin,
            ) {
                visits.append($0.id + ($1 ? " wrap" : ""))
            })
            await writer.wait()
            writer.finish()
            await task.value
        }
        try await decide(1, .review)
        #expect(firstWindow.confirmation?.write == writer.pending.last)
        #expect(sibling.confirmation == nil)
        #expect(visits == ["d"])
        #expect(sibling.wrap == nil && !sibling.writing)
        try await decide(3, .skip)
        #expect(visits == ["d", "a wrap"])
        #expect(writer.localProgress(source)?.remaining.map(\.id) == ["a"])
        #expect(writer.localProgress(source)?.counts.contains("2 pending") == true)
        try await decide(0, .review)
        #expect(firstWindow.atEnd)
        #expect(visits == ["d", "a wrap"])
    }

    @Test(.timeLimit(.minutes(1)))
    func foldingDuringNextFileLoadKeepsDecisionAndCancelsJump() async throws {
        let example = PullRuleExample()
        let reader = PullReader(example.review)
        let source = ProgressReview.pull(reader.destination())
        let writer = SuspendedDecision(source: source)
        let window = ProgressUI()
        var jumped = false
        let origin = DecisionOrigin(
            position: { .pull(reader.navigationID, reader.top, [:], [], false) },
            draftIssue: { nil },
            available: { _ in
                reader.toggleFile(example.file.id)
                return true
            },
        )
        let task = try #require(window.mark(
            writer,
            write: .init(target: writer.snapshot.files[0].target, action: .review),
            origin: origin,
        ) { _, _ in jumped = true })
        await writer.wait()
        writer.finish()
        await task.value
        #expect(reader.isHidden(example.file.id))
        #expect(writer.localProgress(source)?.waiting("a") == true)
        #expect(!jumped)
    }

    enum Interruption: CaseIterable, Sendable {
        case typed
        case navigated
        case leftWindow
        case reset
        case offline
        case failedDraft
    }

    @Test(.timeLimit(.minutes(1)), arguments: Interruption.allCases)
    func interruptedSavesNeverStealTheReader(interruption: Interruption) async throws {
        let writer = SuspendedDecision(source: plan)
        let window = ProgressUI()
        var navigation = UUID()
        var editor: String?
        var issue: String?
        var visits = [String]()
        let origin = DecisionOrigin(
            position: { .plan(navigation, .init(page: "b", block: nil), editor, nil, false) },
            draftIssue: { issue },
            available: { _ in interruption != .offline },
        )
        let task = try #require(window.mark(
            writer,
            write: .init(
                target: writer.snapshot.files[1].target,
                action: .review,
            ),
            origin: origin,
        ) { file, _ in
            visits.append(file.id)
        })
        await writer.wait()
        switch interruption {
            case .typed: editor = "new reply"
            case .navigated: navigation = UUID()
            case .leftWindow: window.movement.cancel()
            case .reset: writer.generation = UUID()
            case .offline: break
            case .failedDraft: issue = "Could not save"
        }
        writer.finish()
        await task.value
        #expect(visits.isEmpty)
        #expect(writer.localProgress(plan)?.waiting("b") == true)
        if interruption == .offline {
            #expect(window.notice?.contains("d is unavailable") == true)
        }
    }

    @Test(.timeLimit(
        .minutes(1),
    )) func cancellingAMissingDestinationKeepsTheSavedDecision() async throws {
        let writer = SuspendedDecision(source: plan)
        let window = ProgressUI()
        let navigation = UUID()
        let loading = AsyncStream<Void>.makeStream()
        let release = AsyncStream<Void>.makeStream()
        let origin = DecisionOrigin(
            position: { .plan(navigation, .init(page: "b", block: nil), nil, nil, false) },
            draftIssue: { nil },
            available: { _ in
                loading.continuation.yield(())
                for await _ in release.stream {
                    break
                }
                return true
            },
        )
        let task = try #require(window.mark(
            writer,
            write: .init(
                target: writer.snapshot.files[1].target,
                action: .review,
            ),
            origin: origin,
        ) { _, _ in
            Issue.record("A cancelled jump moved the window")
        })
        await writer.wait()
        writer.finish()
        for await _ in loading.stream {
            break
        }
        #expect(window.preparing?.id == "d")
        window.cancelMovement()
        release.continuation.finish()
        await task.value
        #expect(window.preparing == nil)
        #expect(writer.localProgress(plan)?.waiting("b") == true)
    }

    @Test(.timeLimit(.minutes(1)), arguments: [ProgressState.reviewed, .skipped, .remaining])
    func refreshWhileLoadingTheNextFileHonorsOnlyTheMatchingDecision(
        result: ProgressState,
    ) async throws {
        let writer = SuspendedDecision(source: plan)
        let window = ProgressUI()
        let navigation = UUID()
        let target = writer.snapshot.files[1].target
        var visits = [String]()
        let origin = DecisionOrigin(
            position: { .plan(navigation, .init(page: "b", block: nil), nil, nil, false) },
            draftIssue: { nil },
            available: { _ in
                // The mini rotates the generation even for an ordinary success.
                // Its snapshot can beat the download of the next comparison.
                var files = writer.snapshot.files
                files[1] = .init(path: "b", target: .init(
                    review: target.review,
                    fileID: target.fileID,
                    fingerprint: target.fingerprint,
                    generation: UUID(),
                ), state: result)
                writer.snapshot = .init(
                    review: target.review,
                    version: UUID(),
                    current: true,
                    files: files,
                )
                return true
            },
        )
        let task = try #require(window.mark(
            writer,
            write: .init(target: target, action: .review),
            origin: origin,
        ) {
            file, _ in visits.append(file.id)
        })
        await writer.wait()
        writer.finish()
        await task.value
        #expect(visits == (result == .reviewed ? ["d"] : []))
    }

    @Test func retainedSyntaxLoadsOncePerTextPartAndKeepsTheRawComparison() async {
        let target = SuspendedDecision(source: plan).snapshot.files[0].target
        let file = ProgressFile(
            path: "README.txt",
            target: target,
            state: .remaining,
            canCompare: true,
        )
        let value = ProgressComparison(before: "before", after: "after", parts: [
            ProgressPart(title: "Diagram", newImage: true),
            ProgressPart(title: "Page", lines: [
                PullLine(kind: .deletion, old: 7, new: nil, text: "# Old"),
                PullLine(kind: .addition, old: nil, new: 7, text: "# New"),
            ]),
        ])
        let reading = ComparisonReading(file: file, value: value)
        reading.position = .line(1, 1)
        let run = SyntaxRun(line: 7, start: 0, length: 1, kind: .keyword)
        var requests = [Int]()
        await reading.loadSyntax { _, _ in throw URLError(.notConnectedToInternet) }
        #expect(reading.syntax.isEmpty)
        #expect(reading.value == value)
        for _ in 0 ..< 2 {
            await reading.loadSyntax { requested, part in
                #expect(requested == target)
                requests.append(part)
                return SyntaxPatch(old: [run], new: [])
            }
        }
        #expect(requests == [1])
        #expect(reading.syntax[1]?[.old, 7] == [run])
        #expect(reading.syntax[1]?[.new, 7] == [])
        #expect(reading.value == value)
        #expect(reading.position == .line(1, 1))
    }

    @Test func returningToADecidedComparisonKeepsItsOriginalContentsAndPosition() throws {
        let window = ProgressUI()
        let files = SuspendedDecision(source: plan).snapshot.files
        let original = ProgressComparison(before: "before", after: "after", parts: [])
        window.showComparison(files[0])
        let reading = try #require(window.displayedComparison)
        reading.value = original
        reading.position = .actions
        window.rememberComparison()
        window.showComparison(files[1])
        #expect(window.displayedComparison?.value == nil)
        window.returnToComparison()
        #expect(window.comparison == files[0])
        #expect(window.displayedComparison?.value == original)
        #expect(window.displayedComparison?.position == .actions)
        #expect(window.previousComparison == nil)
    }

    @Test func aPageJumpCanRestoreTheOriginalNamedComparison() throws {
        let pages = ["a", "b"].map { ReviewDocument(id: $0, path: $0, title: $0, blocks: []) }
        let content = ReviewContent(digest: "draft", pages: pages, focus: [], assets: [])
        let display = DisplayedReview(
            reader: ReaderState(content: content, page: pages[0]),
            revision: nil,
        )
        display.showingChanges = true
        display.earlier = ReviewRevision(
            id: "first",
            title: "First",
            author: "Owner",
            explanation: "Initial",
            digest: "old",
            created: .distantPast,
            parents: [],
            base: nil,
            order: [],
        )
        let bookmark = display.progressSource("plan", association: nil, section: display.section)
        #expect(bookmark.url == display.link("plan"))
        #expect(display.progressSource("plan", association: nil, root: true).url != bookmark.url)
        display.comparisonStart = "decision"
        let comparison = display.comparison
        let restore = try #require(display.capturePlanComparison())
        display.resume("b", nil)
        #expect(!display.showingChanges)
        #expect(display.pageID == "b")
        restore()
        #expect(display.showingChanges)
        #expect(display.pageID == "a")
        #expect(display.comparison === comparison)
        #expect(display.comparisonStart == "decision")
    }

    @Test func unresolvedAndRejectedActionsRemainDistinctAndNeverTransfer() {
        let snapshot = SuspendedDecision(source: plan).snapshot
        let target = snapshot.files[0].target
        let obsolete = ProgressTarget(
            review: plan,
            fileID: "old-comparison-handle",
            fingerprint: "changed",
            generation: target.generation,
        )
        let rejected = ProgressWrite(target: obsolete, action: .review)
        let uncertain = ProgressWrite(target: snapshot.files[1].target, action: .skip)
        let accepted = ProgressWrite(target: snapshot.files[3].target, action: .review)
        let progress = LocalProgress(
            snapshot: snapshot,
            pending: [rejected, uncertain],
            problems: [rejected.id: "Changed", uncertain.id: "Retry"],
            uncertain: [uncertain.id],
            accepted: [accepted, rejected],
            paths: [rejected.id: "a"],
        )
        #expect(progress.remaining.map(\.id) == ["a"])
        #expect(progress.status("a")?.contains("Check decision") == true)
        #expect(progress.status("b")?.contains("Pending") == true)
        #expect(progress.status("d")?.contains("Awaiting refresh") == true)
        #expect(progress.counts.contains("1 reviewed"))
        #expect(progress.next(after: "d")?.wrap == true)
    }
}
