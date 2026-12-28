import Foundation
import MrReviewAPI

extension PullSide {
    func location(_ path: String, lines: ClosedRange<Int>) -> String {
        "\(path) · \(lineLabel(lines))"
    }

    func lineLabel(_ lines: ClosedRange<Int>) -> String {
        let range = lines.lowerBound == lines.upperBound ? String(lines.lowerBound) : "\(lines.lowerBound)–\(lines.upperBound)"
        return "\(self == .old ? "Before" : "After") · \(range)"
    }
}

extension CodeAnchor {
    var label: String {
        guard let side, let lines else { return path + " · File" }
        return side.location(path, lines: lines)
    }

    /// Older drafts also pinned the thread's line. Keep those placements
    /// strict when checking whether an existing draft can appear inline.
    func placement(in thread: CodeAnchor?) -> CodeAnchor? {
        guard let thread, target == thread.target,
              path.utf8.elementsEqual(thread.path.utf8),
              (side == nil && lines == nil) || destination == thread.destination
        else { return nil }
        return thread
    }

    var destination: PullDestination {
        PullDestination(
            id: target.id,
            registration: target.registration,
            comparison: target.comparison,
            fileID: target.fileID,
            side: side,
            lines: lines,
        )
    }
}

extension PullReader {
    func codeAnchor(
        _ file: PullFile,
        side: PullSide? = nil,
        lines: ClosedRange<Int>? = nil,
    ) -> CodeAnchor? {
        guard let blob = side == .old ? file.old : file.new ?? (side == nil ? file.old : nil),
              blob.rawPath.elementsEqual(blob.path.utf8) else { return nil }
        var quote = ""
        if let side, let lines {
            guard let patch = section(file.id)?.patch else { return nil }
            var selected = [String]()
            for line in patch.lines {
                guard let n = side == .old ? line.old : line.new,
                      lines.contains(n) else { continue }
                guard n == lines.lowerBound + selected.count else { return nil }
                selected
                    .append(line.text.hasSuffix("\r") ? String(line.text.dropLast()) : line.text)
            }
            guard selected.count == lines.count else { return nil }
            quote = selected.joined(separator: "\n")
        } else if side != nil || lines != nil {
            return nil
        }
        let target = PullRead(
            id: review.metadata.summary.id,
            registration: review.repository.registration,
            comparison: review.diff.id,
            fileID: file.id,
        )
        return CodeAnchor(
            target: target,
            commit: side == .old ? review.diff.mergeBase : review.diff.head,
            path: blob.path,
            side: side,
            lines: lines,
            quote: quote,
        )
    }

    func finishRange(file: PullFile, side: PullSide, line: Int, ask: Bool) {
        guard let code, let start = code.rangeStart, start.target.fileID == file.id,
              start.side == side,
              let first = start.lines?.lowerBound else { return }
        guard let anchor = codeAnchor(
            file,
            side: side,
            lines: min(first, line) ... max(first, line),
        ) else {
            code.operationIssue = "This selection includes unloaded lines. Load more context or choose a shorter range."
            return
        }
        code.rangeStart = nil
        if ask {
            code.open(.question(anchor, nil))
        } else {
            code.edit(anchor)
        }
    }
}

extension CodeReader {
    func file(for thread: CodeThread) -> PullFile? {
        let matches = paths[Data(thread.path.utf8)] ?? []
        return matches.count == 1 ? matches.first : nil
    }

    /// GitHub's diffHunk includes patch syntax and surrounding lines. A reply
    /// targets the thread ID, so pin the file and keep the hunk for display only.
    func replyAnchor(for thread: CodeThread) -> CodeAnchor? {
        guard current, thread.canReply, let file = file(for: thread),
              let blob = file.new ?? file.old,
              blob.path.utf8.elementsEqual(thread.path.utf8),
              blob.rawPath.elementsEqual(thread.path.utf8) else { return nil }
        return CodeAnchor(
            target: .init(
                id: review.metadata.summary.id,
                registration: review.repository.registration,
                comparison: review.diff.id,
                fileID: file.id,
            ),
            commit: review.diff.head,
            path: thread.path,
            side: nil,
            lines: nil,
            quote: "",
        )
    }

    /// Show the thread from the snapshot the reviewer is acting on. A newer
    /// live conversation must never change the destination shown in a preview.
    func displayAnchor(for draft: CodeDraft, in threads: [CodeThread]) -> CodeAnchor? {
        guard let id = draft.threadID else { return draft.anchor }
        guard let thread = threads.first(where: { $0.id == id }),
              !thread.outdated else { return nil }
        return draft.anchor.placement(in: anchor(for: thread))
    }

    func anchor(for thread: CodeThread) -> CodeAnchor? {
        guard current, let file = file(for: thread) else { return nil }
        let side = thread.side
        if let side {
            guard !thread.outdated, thread.lines != nil,
                  thread.startSide == nil || thread.startSide == side,
                  file[side]?.rawPath.elementsEqual(thread.path.utf8) == true else { return nil }
        }
        return CodeAnchor(
            target: .init(
                id: review.metadata.summary.id,
                registration: review.repository.registration,
                comparison: review.diff.id,
                fileID: file.id,
            ),
            commit: side == .old ? review.diff.mergeBase : review.diff.head,
            path: thread.path,
            side: side,
            lines: thread.lines,
            quote: thread.quote,
        )
    }
}

extension PullReader {
    func openLinkedThread() {
        guard let code, let target = linkedThread, let id = target.threadID else { return }
        guard !code.presented else {
            linkedThread = nil
            return
        }
        guard let thread = code.feedback?.threads.first(where: { $0.id == id }) else {
            warning = "The linked GitHub thread is unavailable. Refresh the discussion or inspect it on GitHub."
            return
        }
        linkedThread = nil
        if let anchor = code.anchor(for: thread),
           target
               .fileID == nil ||
               (target.fileID == anchor.target.fileID && target.side == anchor.side && target
                   .lines == anchor.lines)
        {
            go(anchor.destination)
        } else {
            warning = "This thread no longer has a verified placement here. Its original context is in Code discussion."
        }
        code.open(.thread(id))
    }
}

extension CodeReader {
    func link(_ thread: CodeThread) -> PullDestination {
        let anchor = anchor(for: thread)
        return PullDestination(
            id: review.metadata.summary.id,
            registration: review.repository.registration,
            comparison: review.diff.id,
            fileID: anchor?.target.fileID,
            side: anchor?.side,
            lines: anchor?.lines,
            threadID: thread.id,
        )
    }
}
