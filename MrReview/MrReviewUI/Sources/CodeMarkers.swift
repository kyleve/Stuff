import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct CodeMark: Identifiable {
    enum Kind {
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
    let row: PullRow
    var body: some View {
        ForEach(code.marks(in: row)) { mark in
            Button(mark.title, systemSymbol: .bubbleLeft) { mark.open(code) }
                .font(.callout).padding(.horizontal)
        }
    }
}

struct CodeFileActions: View {
    let reader: PullReader
    let code: CodeReader
    let file: PullFile

    var body: some View {
        let marks = code.marks[file.id] ?? []
        if !marks.isEmpty {
            Menu("Discussions and drafts (\(marks.count))") {
                ForEach(marks) { mark in
                    Button(mark.title) { mark.open(code) }
                }
            }
        }
        if let anchor = reader.codeAnchor(file) {
            Menu("Discuss file") {
                Button("Comment on GitHub · Private draft") { code.edit(anchor) }
                Button("Ask privately") { code.open(.question(anchor, nil)) }
            }
        }
    }
}

struct CodeLineActions: View {
    let reader: PullReader
    let code: CodeReader
    let file: PullFile
    let side: PullSide
    let line: Int

    var body: some View {
        Button("Comment on GitHub · Private draft") {
            if let anchor = reader
                .codeAnchor(file, side: side, lines: line ... line)
            {
                code.edit(anchor)
            }
        }
        Button("Ask privately") {
            if let anchor = reader
                .codeAnchor(file, side: side, lines: line ... line)
            {
                code.open(.question(
                    anchor,
                    nil,
                ))
            }
        }
        if let start = code.rangeStart, start.target.fileID == file.id, start.side == side {
            Button("Draft GitHub comment through here") { reader.finishRange(
                file: file,
                side: side,
                line: line,
                ask: false,
            ) }
            Button("Ask privately through here") { reader.finishRange(
                file: file,
                side: side,
                line: line,
                ask: true,
            ) }
        }
        Button("Start range here") { code.rangeStart = reader.codeAnchor(
            file,
            side: side,
            lines: line ... line,
        ) }
    }
}

struct CodePanel: ViewModifier {
    let reader: PullReader
    func body(content: Content) -> some View {
        if let code = reader.code {
            @Bindable var code = code
            content
                .sheet(isPresented: $code.presented) {
                    CodeDiscussionView(reader: reader, code: code)
                }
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
