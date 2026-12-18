import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct CodeMark: Identifiable, Equatable {
    enum Kind: Equatable {
        case thread(CodeThread)
        case draft(CodeDraft)
        case question(CodeExchange)
    }

    let id: String
    let kind: Kind
    let position: PullPosition?

    var title: String {
        switch kind {
            case let .thread(thread): "GitHub · " + thread.status
            case let .draft(draft): "Private draft · " + String(draft.body.prefix(64))
            case let .question(exchange): "Private question · " +
            String(exchange.question.text.prefix(64))
        }
    }

    @MainActor func open(_ code: CodeReader) {
        switch kind {
            case let .thread(thread): code.open(.thread(thread.id))
            case let .draft(draft): code.edit(draft.anchor, thread: draft.threadID, saved: draft)
            case let .question(exchange): code.open(.exchange(exchange.id))
        }
    }
}

extension CodeReader {
    func indexMarks() -> [String: [CodeMark]] {
        func position(_ anchor: CodeAnchor?) -> PullPosition? {
            guard let anchor, (anchor.side == nil) == (anchor.lines == nil) else { return nil }
            return PullPosition(
                file: anchor.target.fileID,
                side: anchor.side,
                line: anchor.lines?.lowerBound,
            )
        }
        var result = [String: [CodeMark]]()
        var threads = [String: CodeAnchor]()
        for thread in feedback?.threads ?? [] {
            guard let file = file(for: thread) else { continue }
            // A missing placement is different from a verified file comment.
            let anchor = thread.outdated ? nil : anchor(for: thread)
            threads[thread.id] = anchor
            result[file.id, default: []].append(.init(
                id: "thread-" + thread.id,
                kind: .thread(thread),
                position: position(anchor),
            ))
        }
        for draft in drafts where draft.anchor.target.comparison == review.diff.id {
            let anchor = draft.anchor
            // A reply follows its verified thread. A fallback file anchor used
            // to reply to outdated code must never become a new file comment.
            let placement: CodeAnchor? = if let id = draft.threadID {
                anchor.placement(in: threads[id])
            } else {
                anchor
            }
            result[anchor.target.fileID, default: []].append(.init(
                id: "draft-" + draft.version.uuidString,
                kind: .draft(draft),
                position: belongsToComparison(anchor) ? position(placement) : nil,
            ))
        }
        for exchange in state?.questions ?? []
            where exchange.question.anchor.target.comparison == review.diff.id
        {
            let anchor = exchange.question.anchor
            result[anchor.target.fileID, default: []].append(.init(
                id: "question-" + exchange.id.uuidString,
                kind: .question(exchange),
                position: position(anchor),
            ))
        }
        return result
    }

    private func belongsToComparison(_ anchor: CodeAnchor) -> Bool {
        guard anchor.target.id == review.metadata.summary.id,
              anchor.target.registration == review.repository.registration,
              anchor.commit == (anchor.side == .old ? review.diff.mergeBase : review.diff.head),
              let file = paths[Data(anchor.path.utf8)]?
                  .first(where: { $0.id == anchor.target.fileID })
        else { return false }
        let blob = anchor.side == .old ? file.old : file
            .new ?? (anchor.side == nil ? file.old : nil)
        return blob?.rawPath.elementsEqual(anchor.path.utf8) == true
    }

    func marks(in row: PullRow) -> [CodeMark] {
        guard row.omitted > 0 else { return marks.onLine(row) }
        return (marks[row.file] ?? []).filter { mark in
            guard let position = mark.position else { return false }
            return row.reveals.contains(position)
        }
    }

    func marks(in block: ReviewBlock, section: PullFileSection) -> [CodeMark] {
        (marks[section.id] ?? []).filter { mark in
            guard let position = mark.position, position.side == section.documentSide,
                  let line = position.line, block.line <= line,
                  line <= block.endLine else { return false }
            return section.document?.page.blocks.first { $0.line <= line && line <= $0.endLine }?
                .id == block.id
        }
    }
}

struct CodeMarks: View {
    let code: CodeReader
    let marks: [CodeMark]

    var body: some View {
        if let first = marks.first {
            Group {
                if marks.count == 1 {
                    Button { first.open(code) } label: { badge }
                        .accessibilityLabel(Text(verbatim: first.title))
                        .help(first.title)
                } else {
                    Menu {
                        ForEach(marks) { mark in
                            Button(mark.title) { mark.open(code) }
                        }
                    } label: { badge }
                        .menuIndicator(.hidden)
                        .accessibilityLabel("\(marks.count) discussions and drafts")
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var badge: some View {
        HStack {
            Image(systemSymbol: .bubbleLeft)
            Text("\(marks.count)").monospacedDigit()
        }
        .font(ReviewFont.subheadline)
        .foregroundStyle(Color.accentColor)
    }
}

struct CodePanel: ViewModifier {
    let reader: PullReader
    func body(content: Content) -> some View {
        if let code = reader.code {
            content
                .modifier(ReviewPanelOwner(panel: .code(reader, code)))
                .alert("Code discussion", isPresented: Binding(
                    get: { !code.presented && code.operationIssue != nil },
                    set: {
                        if !$0, !code.presented {
                            code.operationIssue = nil
                        }
                    },
                )) { Button("OK") { code.operationIssue = nil } }
                message: { Text(code.operationIssue ?? "") }
        } else {
            content
        }
    }
}
