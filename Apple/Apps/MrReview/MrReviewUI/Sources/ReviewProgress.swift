import Foundation
import MrReviewAPI
import MrReviewCore
import Observation
import SwiftUI

extension ProgressSnapshot {
    var isFresh: Bool {
        bookmarks.isEmpty && !files.isEmpty && files.allSatisfy {
            $0.state == .remaining && !$0.changed && !$0.withdrawn && !$0.preferComparison
        }
    }

    var remaining: [ProgressFile] {
        files.filter { $0.state == .remaining }
    }

    var counts: String {
        let skipped = files.count { $0.state == .skipped }
        return "\(remaining.count) remaining · \(skipped) skipped · \(files.count) total"
    }

    func next(
        after current: String?,
        excluding: Set<String> = [],
    ) -> (file: ProgressFile, wrap: Bool)? {
        let start = current.flatMap { id in files.firstIndex { $0.id == id } }.map { $0 + 1 } ?? 0
        if let file = files.dropFirst(start)
            .first(where: { $0.state == .remaining && !excluding.contains($0.id) })
        {
            return (
                file,
                false,
            )
        }
        return remaining.first(where: { !excluding.contains($0.id) }).map { ($0, true) }
    }

    enum ReturnPoint: Equatable {
        case place(String, ProgressReview)
        case remaining(ProgressFile)
        case finished
    }

    /// A save can already be durable on this device while the mini is
    /// processing another write. Only a matching file version may restore it.
    func resumeBookmark(pending: [ProgressWrite], issues: [UUID: String]) -> ProgressBookmark? {
        var latest = bookmarks.first(where: \.currentDevice)
        for write in pending
            where issues[write.id] == nil && write.target.review.sameReview(as: review)
        {
            guard case let .bookmark(location, sequence) = write.action,
                  sequence > (latest?.sequence ?? -1) else { continue }
            let matching = files.first {
                !$0.withdrawn && $0.id == write.target.fileID && $0.target.fingerprint == write
                    .target.fingerprint
            }
            latest = .init(
                deviceID: "local",
                deviceName: "This device",
                currentDevice: true,
                location: location,
                target: write.target,
                sequence: sequence,
                saved: .distantPast,
                restoredFileID: matching?.id,
            )
        }
        return latest
    }

    func resume(from bookmark: ProgressBookmark?) -> ReturnPoint {
        if let bookmark, let id = bookmark.restoredFileID,
           bookmark.location.sameEdition(as: review)
        {
            return .place(id, bookmark.location)
        }
        guard let first = remaining.first else { return .finished }
        if let bookmark, bookmark.restoredFileID == first.id {
            return .place(first.id, bookmark.location)
        }
        return .remaining(first)
    }

    func status(_ group: String) -> String? {
        files.first { $0.id == group }.map(\.statusLabel)
    }
}

extension ProgressFile {
    var statusLabel: String {
        let label = withdrawn ? "Withdrawn · " + state.rawValue : state.rawValue.capitalized
        return changed && state == .remaining ? label + " · Changed" : label
    }

    func decisionTitle(page: Bool, folded: Int?) -> String {
        let name = page ? "page" : "file"
        if withdrawn {
            return "Acknowledge withdrawal"
        }
        return title("Mark \(name) reviewed", page: page, folded: folded)
    }

    func skipTitle(page: Bool, folded: Int?) -> String {
        title(page ? "Skip page" : "Skip file", page: page, folded: folded)
    }

    private func title(_ prefix: String, page: Bool, folded: Int?) -> String {
        guard let folded else { return prefix + " · Includes all folded and offscreen content" }
        guard folded > 0 else { return prefix + " · Includes offscreen content" }
        let units = page ? (folded == 1 ? "block" : "blocks") : (folded == 1 ? "line" : "lines")
        return "\(prefix) · Includes \(folded) folded \(units) and offscreen content"
    }
}

extension ProgressReview {
    var file: String? {
        switch self {
            case let .pull(value): value.fileID
            case let .plan(value): value.pageID
        }
    }

    var page: Bool {
        if case .plan = self {
            true
        } else {
            false
        }
    }

    func sameReview(as other: Self) -> Bool {
        switch (self, other) {
            case let (.pull(a), .pull(b)): a.registration == b.registration && a.id == b.id
            case let (.plan(a), .plan(b)): a.reviewID == b.reviewID && a.association?
            .registration == b.association?.registration
            default: false
        }
    }

    func sameEdition(as other: Self) -> Bool {
        switch (self, other) {
            case let (.pull(a), .pull(b)): a.registration == b.registration && a.id == b.id && a
            .comparison == b.comparison
            case let (.plan(a), .plan(b)): a.reviewID == b.reviewID && a.digest == b.digest && a
            .revision == b.revision
            default: false
        }
    }
}

/// A freshly laid out page has a visible top row even when nobody
/// navigated there. Keep that row from replacing another window's bookmark.
struct ReadingPosition {
    var moved = false
    var saved: ProgressReview?
    var observed: (place: ProgressReview, move: UUID)?
    @MainActor mutating func observe(_ place: ProgressReview, session: ReviewSession) -> UUID {
        if let observed, observed.place == place {
            return observed.move
        }
        let move = session.reserveBookmark(place)
        observed = (place, move)
        saved = nil
        return move
    }

    func shouldSave(_ location: ProgressReview) -> Bool {
        moved && saved != location
    }
}

/// The original target becomes stale when the mini applies the mark. Match
/// the mini's new target to our own receipt before making it actionable.
struct DecisionConfirmation {
    let write: ProgressWrite
    let message: String
    var offered: ProgressTarget?

    init?(_ write: ProgressWrite) {
        self.write = write
        let item = write.target.review.page ? "Page" : "File"
        switch write.action {
            case .review: message = item + " marked reviewed"
            case .skip: message = item + " skipped"
            case .reset, .undo, .acknowledge, .bookmark, .opened: return nil
        }
    }

    enum Status: Equatable {
        case waiting
        case dismiss
        case show(UUID, ProgressTarget?)
    }

    func status(
        receipt: ProgressReceipt?,
        snapshot: ProgressSnapshot,
        local: LocalProgress,
    ) -> Status {
        guard let receipt, receipt.applied, receipt.id == write.id,
              snapshot.current, snapshot.review == write.target.review,
              let file = local.file(write.target.fileID), file.editable,
              !local.hasDecisions, local.covers(write) else { return .dismiss }
        if let offered {
            // A bookmark can advance the ledger without changing Undo. Keep
            // the exact generation we offered, even if the file is marked again.
            guard snapshot.undo == offered, file.target == offered else { return .dismiss }
            return .show(write.id, offered)
        }
        guard receipt.version == snapshot.version, snapshot.undo == file.target,
              file.target.generation != write.target.generation
        else {
            // If another change won the race to refresh, the current Undo
            // could belong to a different mark, even on identical bytes.
            return .show(write.id, nil)
        }
        return .show(write.id, file.target)
    }
}

/// A failed inventory read can outlive a successful reconnect to an unchanged
/// ledger. Only that reader needs another attempt. Keep the attempt ID after
/// success so clearing the failure does not trigger an extra read.
struct ProgressRecovery {
    private struct Failure {
        let error: any Error
        let startedAfter: UUID
    }

    private var failure: Failure?
    private(set) var retry: UUID?
    var problem: (any Error)? {
        failure?.error
    }

    mutating func complete(error: (any Error)?, startedAfter: UUID, latest: UUID) {
        failure = error.map { Failure(error: $0, startedAfter: startedAfter) }
        synchronized(latest)
    }

    mutating func synchronized(_ refresh: UUID) {
        guard let failure, failure.startedAfter != refresh,
              ReviewSession.isOffline(failure.error) else { return }
        retry = refresh
    }
}

/// A tap can wait for a bookmark save, a comparison read and a progress
/// refresh. All three stages belong to the same cancellable navigation.
@MainActor
final class ReviewResume: Equatable {
    let id = UUID()
    fileprivate(set) var cancelled = false

    nonisolated static func == (lhs: ReviewResume, rhs: ReviewResume) -> Bool {
        lhs === rhs
    }
}

@MainActor @Observable
final class ProgressUI {
    var confirmation: DecisionConfirmation?
    let index = ProgressIndex()
    var snapshot: ProgressSnapshot?
    var recovery = ProgressRecovery()
    var problem: (any Error)? {
        recovery.problem
    }

    var notice: String?
    var visible = false
    var awaitingFile: String?
    var remainingOnly = true
    var comparison: ProgressFile?
    var wrap: ProgressFile?
    var writing = false
    var movement = DecisionMovement()
    var wrapOnReader: Bool {
        get { !visible && wrap != nil }
        set {
            if !newValue {
                wrap = nil
            }
        }
    }

    var wrapInPanel: Bool {
        get { visible && wrap != nil }
        set {
            if !newValue {
                wrap = nil
            }
        }
    }

    var startingBookmark: ProgressBookmark?
    var position = ReadingPosition()
    private var opened = Set<ProgressTarget>()
    private var request = UUID()
    private var initial = true

    func refresh(_ session: ReviewSession, source: ProgressReview) async {
        let id = UUID()
        request = id
        let startedAfter = session.pullRefresh
        do {
            let value = try await session.progress(source)
            guard !Task.isCancelled, request == id else { return }
            if initial {
                startingBookmark = value.bookmarks.first(where: \.currentDevice)
                initial = false
            }
            snapshot = value
            recovery.complete(error: nil, startedAfter: startedAfter, latest: session.pullRefresh)
        } catch {
            if !Task.isCancelled, request == id {
                recovery.complete(
                    error: error,
                    startedAfter: startedAfter,
                    latest: session.pullRefresh,
                )
            }
        }
    }

    var atEnd = false
    var preparing: ProgressFile?
    struct PreparedComparison {
        let target: ProgressTarget
        let value: ProgressComparison
    }

    var preparedComparison: PreparedComparison?
    var displayedComparison: ComparisonReading?
    var previousComparison: ComparisonReading?
    var returnToPlanChanges: (() -> Void)?

    func showComparison(_ file: ProgressFile) {
        let prepared = preparedComparison?.target == file.target ? preparedComparison?.value : nil
        preparedComparison = nil
        displayedComparison = ComparisonReading(file: file, value: prepared)
        visible = true
        comparison = file
    }

    func rememberComparison() {
        if let displayedComparison, displayedComparison.file.target == comparison?.target {
            previousComparison = displayedComparison
        }
    }

    func returnToComparison() {
        guard let previousComparison else { return }
        self.previousComparison = nil
        preparedComparison = nil
        displayedComparison = previousComparison
        visible = true
        comparison = previousComparison.file
    }

    private var saving: Task<Void, Never>?
    private(set) var scrollSaves = Set<ProgressTarget>()
    @ObservationIgnored private var previousScroll: Task<Void, Never>?
    @ObservationIgnored private var scrollWrites = [String: UUID]()

    var canReviewScroll: Bool {
        !writing && !visible && comparison == nil && wrap == nil && awaitingFile == nil &&
            !canResume && problem == nil
    }

    func reviewedByScrolling(_ write: ProgressWrite) -> Bool {
        scrollWrites[write.target.fileID] == write.id
    }

    /// Keep the order of crossings for Undo, even if a previous save is still
    /// waiting for the local store. A scroll never requests the next file.
    @discardableResult func reviewScrolledFile(
        _ session: any DecisionWriter,
        target: ProgressTarget,
        generation: UUID,
        origin: DecisionOrigin,
    ) -> Task<Void, Never>? {
        guard canReviewScroll, generation == session.generation, origin.draftIssue() == nil,
              scrollSaves.insert(target).inserted else { return nil }
        confirmation = nil
        let previous = previousScroll
        let task = Task {
            defer {
                scrollSaves.remove(target)
                if scrollSaves.isEmpty {
                    previousScroll = nil
                }
            }
            await previous?.value
            // Opening the progress panel after crossing the boundary must not
            // lose an accepted gesture. Only the pairing and file decision
            // still need to match after an earlier save finishes.
            guard generation == session.generation,
                  session.localProgress(target.review)?.scrollTarget(target.fileID) == target
            else { return }
            let write = ProgressWrite(target: target, action: .review)
            scrollWrites[target.fileID] = write.id
            do {
                _ = try await session.queueDecision(write)
            } catch {
                if session.generation == generation {
                    notice = explanation(error)
                }
            }
        }
        previousScroll = task
        return task
    }

    @ObservationIgnored private var resumeIntent: UUID?
    @ObservationIgnored private var canResume = false
    @ObservationIgnored private var requestedResume: ReviewResume?

    func requestResume() -> ReviewResume {
        cancelResume()
        let request = ReviewResume()
        requestedResume = request
        return request
    }

    private func cancelResume() {
        requestedResume?.cancelled = true
        canResume = false
    }

    func beginResume(_ intent: UUID?) {
        // A background progress update can restart the same refresh task.
        // Only a new user request can reinstate a cancelled jump.
        guard intent != resumeIntent else { return }
        resumeIntent = intent
        if let requestedResume {
            canResume = requestedResume.id == intent && !requestedResume.cancelled
        } else {
            canResume = intent != nil
        }
    }

    func consumeResume(_ intent: UUID) -> Bool {
        guard canResume, intent == resumeIntent else { return false }
        canResume = false
        return true
    }

    func cancelMovement() {
        cancelResume()
        movement.cancel()
        // The decision must still reach disk. Only a destination read may be
        // cancelled after the save is durable.
        if preparing != nil {
            saving?.cancel()
        }
    }

    @discardableResult func mark(
        _ session: any DecisionWriter,
        write: ProgressWrite,
        origin: DecisionOrigin,
        advance: @escaping @MainActor (ProgressFile, Bool) -> Void,
    ) -> Task<Void, Never>? {
        guard !writing else { return nil }
        if let issue = origin.draftIssue() {
            notice = issue
            return nil
        }
        confirmation = nil
        let position = origin.position()
        let generation = session.generation
        cancelResume()
        movement.begin(write)
        let earlierSaves = previousScroll
        writing = true
        atEnd = false
        notice = nil
        let task = Task {
            defer {
                preparing = nil
                saving = nil
                writing = false
                movement.cancel()
            }
            // Keep Undo and Next remaining in reading order when the user
            // presses Reviewed while an earlier file is still being saved.
            await earlierSaves?.value
            guard session.generation == generation else { return }
            do {
                let saved = try await session.queueDecision(write)
                guard movement.permits(saved), session.generation == generation,
                      origin.position() == position, origin.draftIssue() == nil,
                      let progress = session.localProgress(write.target.review),
                      progress.covers(write) else { return }
                confirmation = DecisionConfirmation(write)
                guard let next = progress.next(
                    after: write.target.fileID,
                    deferring: origin.deferredFiles(),
                ) else {
                    atEnd = true
                    return
                }
                preparing = next.file
                let available: Bool
                let comparison: ProgressComparison?
                if next.file.preferComparison || next.file.withdrawn {
                    comparison = next.file.canCompare ? try await session
                        .compare(next.file.target) : nil
                    available = true
                } else {
                    comparison = nil
                    available = try await origin.available(next.file)
                }
                guard movement.consume(saved), session.generation == generation,
                      origin.position() == position, origin.draftIssue() == nil,
                      let current = session.localProgress(write.target.review),
                      current.covers(write),
                      let stillNext = current.next(
                          after: write.target.fileID,
                          deferring: origin.deferredFiles(),
                      ),
                      stillNext.file.target == next.file.target,
                      stillNext.wrap == next.wrap else { return }
                guard available else {
                    notice = "Saved here. " + next.file.path + " is unavailable offline. Choose a saved item in Review progress or reconnect."
                    return
                }
                preparedComparison = comparison.map { PreparedComparison(
                    target: next.file.target,
                    value: $0,
                ) }
                advance(stillNext.file, stillNext.wrap)
            } catch {
                guard !Task.isCancelled, session.generation == generation else { return }
                if let preparing, ReviewSession.isOffline(error) {
                    notice = "Saved here. " + preparing.path + " is unavailable offline."
                } else if let preparing {
                    notice = "Saved here. " + preparing
                        .path + " is unavailable. " + explanation(error)
                        + " Choose another item in Review progress."
                } else {
                    notice = explanation(error)
                }
            }
        }
        saving = task
        return task
    }

    func visit(_ session: ReviewSession, file: ProgressFile) {
        guard snapshot?.current == true, file.state == .remaining, !file.withdrawn,
              opened.insert(file.target).inserted else { return }
        // A fast scroll can cancel the next bookmark. The opening still
        // matters if a later push interrupts this unfinished review.
        Task {
            do { _ = try await session.mark(.init(target: file.target, action: .opened)) }
            catch {
                opened.remove(file.target)
                notice = explanation(error)
            }
        }
    }
}
