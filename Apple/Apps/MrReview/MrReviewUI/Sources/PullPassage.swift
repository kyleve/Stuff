import MrReviewAPI
import SwiftUI

struct PullLineText: View {
    let line: PullLine
    let side: PullSide
    let prose: PullProse?
    var continuation: [PullLine] = []
    var runs: [SyntaxRun] = []

    var body: some View {
        if let passage = prose?.passage(line, side: side, continuation: continuation) {
            if let table = passage.table {
                PullTableRow(table: table)
            } else {
                PullPassage(passage: passage)
            }
        } else {
            SyntaxText(
                source: line.text,
                runs: runs,
                firstLine: (side == .old ? line.old : line.new) ?? 1,
            )
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct PullPassage: View {
    let passage: PullProse.Passage
    @Environment(\.reviewStyle) private var style

    private var font: Font {
        switch passage.role {
            case let .heading(level): style.reader.type.heading(level: level)
            case .body, .quote: style.reader.body
        }
    }

    var body: some View {
        readingText(passage.text, font: font)
            .lineSpacing(style.reader.lineSpacing)
            .textSelection(.enabled)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, passage.role == .quote ? style.mark.inset : 0)
            .overlay(alignment: .leading) {
                if passage.role == .quote {
                    Rectangle().fill(.secondary).frame(width: style.mark.ruleWidth)
                }
            }
            .accessibilityAddTraits(isHeading ? .isHeader : [])
            .frame(maxWidth: style.reader.width, alignment: .leading)
    }

    private var isHeading: Bool {
        if case .heading = passage.role {
            return true
        }
        return false
    }
}
