import Foundation
import MrReviewAPI
import Observation

@MainActor @Observable
final class PullReader {
    let review: PullReview
    let map: ReviewMap<String>
    let indices: [String: Int]
    let focus: [String: [PullFocus]]
    struct Entry: Identifiable {
        enum Kind {
            case header
            case hidden
            case image
            case status
            case line(PullRow)
        }

        let id: PullPosition
        let file: PullFile
        let kind: Kind
    }

    private(set) var entries: [Entry] = []
    private(set) var patches: [String: PullPatch] = [:]
    private(set) var projections: [String: PullProjection] = [:]
    private(set) var errors: [String: String] = [:]
    private(set) var contexts: [String: Int] = [:]
    private(set) var requests: [String: UUID] = [:]
    private(set) var expanded: Set<String> = []
    private(set) var only = false
    private(set) var split = false
    private(set) var target: PullDestination?
    private var waiting = false
    // A split row can pair an addition with a deletion. Remember which
    // coordinate entered it until the reader actually moves elsewhere.
    private var splitOrigin: PullPosition?
    private var pairedRow: PullPosition?
    var top: PullPosition?
    var scroll: Scroll?
    var warning: String?
    var filesOpen = false
    var focusOpen = false
    var splitPreferred = false

    struct Scroll: Identifiable {
        let id = UUID()
        let position: PullPosition
    }

    private struct Return {
        let position: PullPosition?
        let only: Bool
        let expanded: Set<String>
        let target: PullDestination?
    }

    private var history: [Return] = []
    var canGoBack: Bool {
        !history.isEmpty
    }

    init(_ review: PullReview, pinned: PullDestination? = nil) {
        self.review = review
        let files = review.diff.files
        indices = Dictionary(uniqueKeysWithValues: files.enumerated().map { (
            $0.element.id,
            $0.offset,
        ) })
        focus = Dictionary(grouping: review.focus.filter { $0.fileID != nil }, by: { $0.fileID! })
        map = ReviewMap(files.enumerated().map { i, file in
            .init(
                id: file.id,
                title: "\(file.path) · File \(i + 1) of \(files.count)",
                group: file.id,
                weight: min(file.additions ?? 0, Int.max / 2) + min(
                    file.deletions ?? 0,
                    Int.max / 2,
                ),
            )
        })
        compose()
        if let pinned, pinned.fileID != nil {
            go(pinned, remember: false)
        }
    }

    var current: Int {
        top.flatMap { indices[$0.file] } ?? 0
    }

    var currentRow: PullRow? {
        guard let top, let projection = projections[top.file],
              let i = projection.byID[top] else { return nil }
        return projection.rows[i]
    }

    var fraction: Double {
        guard let row = currentRow, let projection = projections[row.file] else { return 0 }
        return Double(row.ordinal) / Double(max(1, projection.total - 1))
    }

    var change: String? {
        guard let row = currentRow, row.hunk > 0,
              let projection = projections[row.file] else { return nil }
        return "Change \(row.hunk) of \(projection.hunks)"
    }

    func source(_ file: PullFile, side: PullSide, lines: ClosedRange<Int>? = nil) -> URL? {
        guard let blob = file[side], Data(blob.path.utf8) == blob.rawPath,
              !blob.path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." })
        else { return nil }
        var parts = URLComponents()
        parts.scheme = "https"
        parts.host = "github.com"
        let commit = side == .old ? review.diff.mergeBase : review.diff.head
        parts.path = "/\(review.repository.name)/blob/\(commit)/\(blob.path)"
        if let lines {
            parts.fragment = "L\(lines.lowerBound)-L\(lines.upperBound)"
        }
        return parts.url
    }

    func destination(
        _ file: String? = nil,
        side: PullSide? = nil,
        lines: ClosedRange<Int>? = nil,
    ) -> PullDestination {
        .init(
            id: review.metadata.summary.id,
            registration: review.repository.registration,
            comparison: review.diff.id,
            fileID: file,
            side: side,
            lines: lines,
        )
    }

    func go(_ next: PullDestination, remember: Bool = true) {
        guard let file = next.fileID, indices[file] != nil else {
            warning = "This file is missing from the selected comparison."
            return
        }
        if remember {
            history.append(Return(
                position: top,
                only: only,
                expanded: expanded,
                target: target,
            ))
        }
        let previous = target?.fileID
        filesOpen = false
        focusOpen = false
        warning = nil
        target = next
        waiting = next.lines != nil
        if let previous, previous != file {
            project(previous)
        }
        if only, next.lines == nil {
            expanded.insert(file)
        }
        scroll = Scroll(position: .init(file: file))
        project(file)
        compose()
    }

    func back() {
        guard let saved = history.popLast() else { return }
        warning = nil
        target = saved.target
        waiting = false
        only = saved.only
        expanded = saved.expanded
        rebuild()
        restore(saved.position ?? .init(file: ""))
    }

    func isHidden(_ file: String) -> Bool {
        only && !expanded.contains(file) && target?.fileID != file &&
            !(focus[file]?.contains { $0.issue == nil } ?? false)
    }

    func reveal(_ file: String) {
        expanded.insert(file)
        project(file)
        compose()
    }

    func toggleFocus() {
        only.toggle()
        rebuild()
        restore(top)
    }

    func setSplit(_ enabled: Bool) {
        guard split != enabled else { return }
        let old = !enabled && top == pairedRow ? splitOrigin ?? top : top
        split = enabled
        rebuild()
        restore(old)
        splitOrigin = enabled ? old : nil
        pairedRow = enabled ? scroll?.position : nil
    }

    private func restore(_ position: PullPosition?) {
        guard let position else { return }
        var restored = entries
            .contains { $0.id == position } ? position : PullPosition(file: position.file)
        if let number = position.line, let rows = projections[position.file]?.rows,
           let match = rows.first(where: { $0.intersects(position.side, number ... number) })
        {
            restored = match.id
        }
        scroll = Scroll(position: restored)
    }

    func retry(_ file: String, more: Bool = false) {
        if more {
            contexts[file] = min(100_000, max(100, (contexts[file] ?? 3) * 5))
        }
        errors[file] = nil
        requests[file] = UUID()
    }

    func load(_ file: String, using fetch: (Int) async throws -> PullPatch) async {
        guard !isHidden(file), errors[file] == nil,
              patches[file] == nil || requests[file] != nil else { return }
        let request = requests[file]
        do {
            let patch = try await fetch(contexts[file] ?? 3)
            guard !Task.isCancelled, requests[file] == request,
                  patch.file.id == file else { return }
            display(patch)
        } catch {
            if !Task.isCancelled,
               requests[file] == request
            {
                errors[file] = error.localizedDescription
                if waiting, target?.fileID == file {
                    warning = error.localizedDescription
                }
            }
        }
    }

    func display(_ patch: PullPatch) {
        let file = patch.file.id
        guard let index = indices[file], review.diff.files[index] == patch.file else { return }
        if let issue = patch.issue, patches[file]?.lines.isEmpty == false {
            // Keep the original comparison if a larger context exceeds a limit.
            errors[file] = issue
            if waiting, target?.fileID == file {
                warning = issue
            }
            requests[file] = nil
            return
        }
        patches[file] = patch
        requests[file] = nil
        project(file)
        compose()
    }

    private func rebuild() {
        for file in patches.keys {
            project(file)
        }
        compose()
    }

    /// Every scroll target must be a direct child. A nested, variable-size
    /// group can make SwiftUI construct preceding files to reach a deep link.
    private func compose() {
        var result: [Entry] = []
        for file in review.diff.files {
            result.append(Entry(id: .init(file: file.id), file: file, kind: .header))
            let status = PullPosition(file: file.id, ordinal: -2)
            if isHidden(file.id) {
                result.append(Entry(id: status, file: file, kind: .hidden))
            } else if file.isImage {
                result.append(Entry(id: status, file: file, kind: .image))
            } else {
                result.append(Entry(id: status, file: file, kind: .status))
                for row in projections[file.id]?.rows ?? [] {
                    result.append(Entry(id: row.id, file: file, kind: .line(row)))
                }
            }
        }
        entries = result
    }

    private func project(_ file: String) {
        guard let patch = patches[file] else { return }
        let value = PullProjection(
            patch: patch,
            split: split,
            focus: focus[file] ?? [],
            only: only && !expanded.contains(file),
            target: target?.fileID == file ? target : nil,
        )
        projections[file] = value
        guard waiting, target?.fileID == file else { return }
        if let jump = value.jump {
            waiting = false
            warning = nil
            if split {
                splitOrigin = PullPosition(
                    file: file,
                    side: target?.side,
                    line: target?.lines?.lowerBound,
                )
                pairedRow = jump
            }
            scroll = Scroll(position: jump)
        } else if (contexts[file] ?? 3) < 100_000, patch.issue == nil {
            contexts[file] = 100_000
            retry(file)
            warning = "Looking for that range beyond the changed lines…"
        } else {
            warning = "That range isn’t in the available context. Inspect the exact source revision on GitHub."
        }
    }
}
