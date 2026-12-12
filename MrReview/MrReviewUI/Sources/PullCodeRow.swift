import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullCodeRow: View {
    let reader: PullReader
    let row: PullRow
    @Environment(\.reviewStyle) private var style

    var body: some View {
        // Keep ordinary code lines out of the focus and annotation layout.
        // They still share the same text, gutter, comment and link controls.
        if row.reasons.isEmpty, row.level != .critical, !row.focused,
           !reader.showsProse(row.file)
        {
            // A jump can select a line while its gutter popover is open.
            // Keep the button mounted across that highlight change.
            line.overlay(alignment: .leading) {
                if row.selected {
                    Rectangle().fill(style.diff.marker).frame(width: style.mark.ruleWidth)
                }
            }
        } else {
            annotated
        }
    }

    private var line: some View {
        HStack(alignment: .firstTextBaseline, spacing: 0) {
            content
            if let code = reader.code {
                CodeMarks(code: code, marks: code.marks(in: row))
                    .padding(.horizontal, style.diff.lineInset)
            }
        }
        .padding(.horizontal, style.diff.margin)
        .font(style.reader.code)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var annotated: some View {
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
            line
        }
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

    @ViewBuilder private func cell(_ line: PullLine?, side: PullSide) -> some View {
        if let line {
            PullChangeLine(
                line: line,
                side: side,
                prose: reader.showsProse(row.file) ? reader.section(row.file)?.prose : nil,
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
                    )
                }
            }
        } else {
            Color.clear.frame(maxWidth: .infinity)
        }
    }
}
