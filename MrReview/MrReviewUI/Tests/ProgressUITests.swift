import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct ProgressUITests {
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

        let mark = ProgressWrite(target: file.target, action: .review)
        let queued = try #require(read(moved, pending: [mark]))
        #expect(queued.waiting(file.id))
        #expect(!first.waiting(file.id))
        let failed = try #require(read(moved, pending: [mark], problems: [mark.id: "Changed"]))
        #expect(failed.needsAttention(file.id))
        #expect(!failed.waiting(file.id))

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
    private var pending = [ProgressWrite]()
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
