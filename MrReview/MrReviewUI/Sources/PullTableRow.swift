import SwiftUI

/// Each diff line is independently selectable and reusable. Give its cells the
/// same column widths as its neighbors without binding their scroll positions.
struct PullTableRow: View {
    let table: PullProse.Passage.Table
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ViewThatFits(in: .horizontal) {
            VStack(alignment: .leading, spacing: style.reader.paragraphSpacing) {
                if table.showsHeader {
                    PullTableColumns(cells: table.headers, header: true)
                }
                if table.isDivider || (table.showsHeader && !table.cells.isEmpty) {
                    TableDivider()
                }
                if !table.cells.isEmpty {
                    PullTableColumns(cells: table.cells, header: false)
                }
            }
            CompactTableRow(table: table)
        }
        .textSelection(.enabled)
        .lineSpacing(style.reader.lineSpacing)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

private struct TableDivider: View {
    var body: some View {
        VStack { Divider() }.accessibilityLabel("Column separator")
    }
}

private struct PullTableColumns: View {
    let cells: [AttributedString]
    let header: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(alignment: .top, spacing: style.reader.spacing) {
            ForEach(cells.indices, id: \.self) { column in
                readingText(
                    cells[column],
                    font: header ? style.reader.body.bold() : style.reader.body,
                )
                .accessibilityAddTraits(header ? .isHeader : [])
                .frame(
                    idealWidth: style.reader.type.pointSize * style.diff.tableColumnEms,
                    maxWidth: .infinity,
                    alignment: .leading,
                )
            }
        }
    }
}

private struct CompactTableRow: View {
    let table: PullProse.Passage.Table
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if table.cells.isEmpty {
            if table.isDivider {
                TableDivider()
            } else {
                VStack(alignment: .leading) {
                    ForEach(table.headers.indices, id: \.self) { column in
                        readingText(table.headers[column], font: style.reader.body.bold())
                    }
                }
                .accessibilityAddTraits(.isHeader)
            }
        } else {
            TableFields(table: table)
        }
    }
}

private struct TableFields: View {
    let table: PullProse.Passage.Table
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Grid(
            alignment: .topLeading,
            horizontalSpacing: style.reader.spacing,
            verticalSpacing: style.reader.paragraphSpacing,
        ) {
            ForEach(table.cells.indices, id: \.self) { column in
                GridRow {
                    readingText(table.headers[column], font: style.reader.subheading)
                        .foregroundStyle(.secondary)
                    readingText(table.cells[column], font: style.reader.body)
                }
            }
        }
        .padding(.vertical, style.reader.paragraphSpacing)
    }
}
