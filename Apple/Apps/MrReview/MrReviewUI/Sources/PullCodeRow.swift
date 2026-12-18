import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullCodeRow: View {
    let reader: PullReader
    let row: PullRow
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if reader.showsProse(row.file), !reader.split {
            annotatedRow
                .frame(maxWidth: style.reader.width, alignment: .leading)
                .frame(maxWidth: .infinity)
        } else {
            annotatedRow
        }
    }

    @ViewBuilder private var annotatedRow: some View {
        let marks = reader.code?.marks(in: row) ?? []
        if let code = reader.code, !marks.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                source(marks)
                VStack(alignment: .leading, spacing: 0) {
                    InlineComments(reader: reader, code: code, marks: marks)
                }
                .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { height in
                    reader.inlineHeights[row.id] = height
                }
                .onDisappear { reader.inlineHeights[row.id] = nil }
            }
        } else {
            source([])
        }
    }

    @ViewBuilder private func source(_ marks: [CodeMark]) -> some View {
        // Keep ordinary code lines out of the focus and annotation layout.
        // They still share the same text, gutter, comment and link controls.
        if row.reasons.isEmpty, row.level != .critical, !row.focused,
           !reader.showsProse(row.file)
        {
            // A jump can select a line while its gutter popover is open.
            // Keep the button mounted across that highlight change.
            line(marks).overlay(alignment: .leading) {
                if row.selected {
                    Rectangle().fill(style.diff.marker).frame(width: style.mark.ruleWidth)
                }
            }
        } else {
            annotated(marks)
        }
    }

    private func line(_ marks: [CodeMark]) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            content
            if let code = reader.code, !marks.isEmpty {
                CodeMarks(code: code, marks: marks.filter { mark in
                    if case .question = mark.kind {
                        return true
                    }
                    return false
                })
                .padding(.horizontal, style.diff.lineInset)
            }
        }
        .padding(.trailing, style.diff.margin)
        .padding(.leading, style.diff.lineInset)
        .background {
            if !reader.split, let line = row.after ?? row.before {
                line.kind.fill(style.diff)
            }
        }
        .font(style.reader.code)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func annotated(_ marks: [CodeMark]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(row.reasons.indices, id: \.self) { i in
                PullFocusNote(reason: row.reasons[i], summary: reader.review.metadata.summary)
            }
            if row.level == .critical {
                Button("Critical", systemSymbol: .exclamationmarkTriangle) {
                    reader.explaining = row.coordinate
                }
                .font(ReviewFont.subheadline.bold()).buttonStyle(.plain)
                .accessibilityHint("Explain this review rule")
                .padding(.horizontal, style.diff.margin)
                .padding(.vertical, style.diff.lineInset)
            }
            line(marks)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(row.level == .critical ? style.diff.critical : Color.clear)
        .background(reader.showsProse(row.file) ? style.reader.paper : Color.clear)
        .overlay(alignment: .leading) {
            if row.selected || row.focused {
                Rectangle().fill(row.selected ? style.diff.marker : style.mark.tint)
                    .frame(width: style.mark.ruleWidth)
            }
        }
    }

    @ViewBuilder private var content: some View {
        if row.before?.kind == .header || row.before?.kind == .note {
            Text(verbatim: row.before?.text ?? "").foregroundStyle(style.deck.muted)
                .font(style.diff.lineLabel.monospaced())
                .padding(.leading, style.diff.margin)
                .padding(.vertical, style.diff.lineInset)
        } else if reader.split {
            HStack(alignment: .top, spacing: 0) {
                cell(row.before, side: .old)
                Divider()
                cell(row.after, side: .new)
            }.fixedSize(horizontal: false, vertical: true)
        } else {
            cell(row.after ?? row.before, side: row.after == nil ? .old : .new)
        }
    }

    @ViewBuilder private func cell(_ line: PullLine?, side: PullSide) -> some View {
        if let line {
            PullChangeLine(
                line: line,
                side: side,
                continuation: row.continuation,
                tintCell: reader.split,
                prose: reader.showsProse(row.file) ? reader.section(row.file)?.prose : nil,
                runs: reader.section(row.file)?.syntax?[
                    side,
                    (side == .old ? line.old : line.new) ?? 0,
                ] ?? [],
            ) {
                if let value = side == .old ? line.old : line.new {
                    // Unified context has one button. Its popover still offers both source
                    // versions.
                    PullLineNumber(
                        reader: reader,
                        file: row.file,
                        side: side,
                        value: value,
                        previous: !reader.split && side == .new ? line.old : nil,
                        paragraph: row.continuation.isEmpty ? [] : [line] + row.continuation,
                    )
                }
            }
        } else {
            Color.clear.frame(maxWidth: .infinity)
        }
    }
}
