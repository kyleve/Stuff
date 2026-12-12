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
            guard let anchor, let side = anchor.side,
                  let line = anchor.lines?.lowerBound else { return nil }
            return PullPosition(file: anchor.target.fileID, side: side, line: line)
        }
        var result = [String: [CodeMark]]()
        for thread in feedback?.threads ?? [] {
            guard let file = file(for: thread) else { continue }
            result[file.id, default: []].append(.init(
                id: "thread-" + thread.id,
                kind: .thread(thread),
                position: position(anchor(for: thread)),
            ))
        }
        for draft in drafts where draft.anchor.target.comparison == review.diff.id {
            result[draft.anchor.target.fileID, default: []].append(.init(
                id: "draft-" + draft.version.uuidString,
                kind: .draft(draft),
                position: position(draft.anchor),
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

    func marks(in row: PullRow) -> [CodeMark] {
        (marks[row.file] ?? []).filter { mark in
            guard let position = mark.position else { return false }
            return row.omitted > 0 ? row.reveals.contains(position) : row.sourceIDs
                .contains(position)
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
            Image(systemSymbol: .bubbleLeftFill)
            Text("\(marks.count)")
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
