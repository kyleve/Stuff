import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullCodeRow: View {
    let reader: PullReader
    let row: PullRow
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(row.reasons.indices, id: \.self) { i in
                Text("Focus · \(row.reasons[i])").font(ReviewFont.callout.weight(.semibold))
                    .padding(.vertical, style.mark.inset)
                    .padding(.horizontal, style.diff.margin).foregroundStyle(style.mark.tint)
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
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                content
                if let code = reader.code {
                    CodeMarks(code: code, marks: code.marks(in: row))
                        .padding(.horizontal, style.diff.lineInset)
                }
            }
            .padding(.horizontal, style.diff.margin)
        }
        .font(style.reader.code)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(row.level == .critical ? style.diff.critical : row.focused ? style.mark
            .fill : Color.clear)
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
            Text(verbatim: row.before?.text ?? "").foregroundStyle(.secondary)
                .font(style.diff.lineLabel.monospaced())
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

    private func cell(_ line: PullLine?, side: PullSide) -> some View {
        HStack(alignment: .firstTextBaseline) {
            if !reader.split, reader.showsProse(row.file), let line {
                // Give prose one gutter. On shared context the number still
                // offers both versions for comments, ranges and links.
                number(line.new ?? line.old, side: side, previous: line.new == nil ? nil : line.old)
            } else {
                if !reader.split || side == .old {
                    number(line?.old, side: .old)
                }
                if !reader.split || side == .new {
                    number(line?.new, side: .new)
                }
            }
            if let line {
                Text(line.kind == .addition ? "+" : line.kind == .deletion ? "−" : " ")
                    .foregroundStyle(line.kind == .addition ? style.diff.plus : style.diff.minus)
                PullLineText(
                    line: line,
                    side: side,
                    prose: reader.showsProse(row.file) ? reader.section(row.file)?.prose : nil,
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, style.diff.lineInset)
        .background(line?.kind == .addition ? style.diff.added : line?.kind == .deletion ? style
            .diff.removed : .clear)
    }

    private func number(_ value: Int?, side: PullSide, previous: Int? = nil) -> some View {
        Group {
            if let value {
                PullLineNumber(
                    reader: reader,
                    file: row.file,
                    side: side,
                    value: value,
                    previous: previous,
                )
            } else {
                // Preserve both source columns on additions and deletions.
                Text("0").hidden()
            }
        }
        .frame(width: style.diff.gutter, alignment: .trailing)
    }
}
