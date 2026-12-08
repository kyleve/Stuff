import MrReviewAPI
import SwiftUI

struct PullCodeRow: View {
    let reader: PullReader
    let row: PullRow
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(row.reasons.indices, id: \.self) { i in
                Text("Focus · \(row.reasons[i])").font(.callout.weight(.semibold))
                    .padding(.vertical, style.mark.inset)
                    .padding(.horizontal, style.diff.margin).foregroundStyle(style.mark.tint)
            }
            if row.level == .critical {
                Button("Critical · Why this rule?") { reader.explaining = row.coordinate }
                    .font(.callout.bold()).padding(.horizontal, style.diff.margin)
            }
            if row.before?.kind == .header || row.before?.kind == .note {
                Text(verbatim: row.before?.text ?? "").foregroundStyle(.secondary)
                    .padding(.horizontal)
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
        .font(style.reader.code)
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(row.level == .critical ? style.diff.critical : row.focused ? style.mark
            .fill : Color.clear)
        .overlay(alignment: .leading) {
            if row.selected || row.focused {
                Rectangle().fill(row.selected ? style.diff.marker : style.mark.tint)
                    .frame(width: style.mark.ruleWidth)
            }
        }
    }

    private func cell(_ line: PullLine?, side: PullSide) -> some View {
        HStack(alignment: .firstTextBaseline) {
            if !reader.split || side == .old {
                number(line?.old, side: .old)
            }
            if !reader.split || side == .new {
                number(line?.new, side: .new)
            }
            if let line {
                Text(line.kind == .addition ? "+" : line.kind == .deletion ? "−" : " ")
                Text(verbatim: line.text).textSelection(.enabled).fixedSize(
                    horizontal: false,
                    vertical: true,
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(line?.kind == .addition ? style.diff.added : line?.kind == .deletion ? style
            .diff.removed : .clear)
    }

    private func number(_ value: Int?, side: PullSide) -> some View {
        Group {
            if let value {
                Menu {
                    if let code = reader.code, let index = reader.indices[row.file] {
                        CodeLineActions(
                            reader: reader,
                            code: code,
                            file: reader.review.diff.files[index],
                            side: side,
                            line: value,
                        )
                    }
                    if reader.classification(row.file) != nil {
                        Button("Why this rule?") {
                            reader.explaining = .init(file: row.file, side: side, line: value)
                        }
                    }
                    ShareLink(
                        "Share this line",
                        item: reader.destination(row.file, side: side, lines: value ... value).url,
                    )
                } label: {
                    Text(verbatim: String(value)).foregroundStyle(.secondary)
                }
                .menuStyle(.button)
                .buttonStyle(.plain)
                .accessibilityLabel("\(side == .old ? "Before" : "After") line \(value)")
            } else {
                // Preserve both source columns on additions and deletions.
                Text("0").hidden()
            }
        }
        .frame(width: style.diff.gutter, alignment: .trailing)
    }
}
