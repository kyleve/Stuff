import Foundation
import MrReviewAPI
import MrReviewCore
import Observation
import SwiftUI

extension EnvironmentValues {
    @Entry var reviewProgress: ProgressSnapshot?
}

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

    func next(after current: String?) -> (file: ProgressFile, wrap: Bool)? {
        let start = current.flatMap { id in files.firstIndex { $0.id == id } }.map { $0 + 1 } ?? 0
        if let file = files.dropFirst(start).first(where: { $0.state == .remaining }) {
            return (
                file,
                false,
            )
        }
        return remaining.first.map { ($0, true) }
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
        let prefix = "Mark \(name) reviewed"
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

@MainActor @Observable
final class ProgressUI {
    var snapshot: ProgressSnapshot?
    var problem: String?
    var notice: String?
    var visible = false
    var awaitingFile: String?
    var remainingOnly = true
    var comparison: ProgressFile?
    var wrap: ProgressFile?
    var writing = false
    var startingBookmark: ProgressBookmark?
    var position = ReadingPosition()
    private var opened = Set<ProgressTarget>()
    private var request = UUID()
    private var initial = true

    func refresh(_ session: ReviewSession, source: ProgressReview) async {
        let id = UUID()
        request = id
        do {
            let value = try await session.progress(source)
            guard !Task.isCancelled, request == id else { return }
            if initial {
                startingBookmark = value.bookmarks.first(where: \.currentDevice)
                initial = false
            }
            snapshot = value
            problem = nil
        } catch {
            if !Task.isCancelled, request == id {
                problem = explanation(error)
            }
        }
    }

    func mark(_ session: ReviewSession, target: ProgressTarget, action: ProgressAction) {
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            do {
                let receipt = try await session.mark(.init(target: target, action: action))
                if let receipt {
                    notice = receipt.applied ? nil : "The file changed. Check its current state before deciding again."
                } else {
                    notice = "Saved on this device. Waiting for the mini."
                }
                await refresh(session, source: target.review)
            } catch { notice = explanation(error) }
        }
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
