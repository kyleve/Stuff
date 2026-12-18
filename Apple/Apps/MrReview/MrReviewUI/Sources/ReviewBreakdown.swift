import MrReviewAPI
import SFSafeSymbols
import SwiftUI

/// The sheet starts at the content height. Long tables and larger type can
/// scroll without moving the action out of reach.
struct ReviewBreakdown: View {
    let info: ReviewListInfo
    let open: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.reviewStyle) private var style
    @State private var tableHeight: CGFloat?
    @State private var actionHeight: CGFloat?

    var body: some View {
        let sheet = style.breakdown
        let height = (tableHeight ?? sheet.initialHeight) + (actionHeight ?? 0)
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: sheet.sectionGap) {
                    header
                    if let counts = info.changes {
                        BreakdownCard(data: ChangeBreakdown(counts))
                    } else {
                        Text("The change counts are no longer available.")
                    }
                }
                .padding(.horizontal, sheet.inset)
                .padding(.top, sheet.top)
                .onGeometryChange(for: CGFloat.self) { $0.size.height.rounded(.up) } action: {
                    tableHeight = $0
                }
            }
            .frame(maxHeight: tableHeight)
            .scrollBounceBehavior(.basedOnSize)
            Button(action: open) {
                Text("Open review").font(.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .padding(.horizontal, sheet.inset)
            .padding(.top, sheet.sectionGap)
            .padding(.bottom, sheet.bottom)
            .onGeometryChange(for: CGFloat.self) { $0.size.height.rounded(.up) } action: {
                actionHeight = $0
            }
        }
        .frame(idealHeight: height, maxHeight: .infinity, alignment: .top)
        .background(Color(.systemGroupedBackground))
        .presentationSizing(.form.fitted(horizontal: false, vertical: true))
        .presentationDetents([.height(height), .large])
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: style.sidebar.spacing) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: style.sidebar.gap) {
                    Text(verbatim: info.source).font(ReviewFont.callout.weight(.semibold))
                        .foregroundStyle(style.breakdown.secondary)
                    Text("Changes").font(.title.bold())
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: style.sidebar.gap)
                Button("Close", systemSymbol: .xmark) { dismiss() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.glass)
                    .controlSize(.large)
                    .buttonBorderShape(.circle)
                    .keyboardShortcut(.cancelAction)
            }
            Text(verbatim: info.subject?.title ?? info.original)
                .font(ReviewFont.body)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct BreakdownCard: View {
    let data: ChangeBreakdown
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let sheet = style.breakdown
        VStack(alignment: .leading, spacing: sheet.noteGap) {
            ViewThatFits(in: .horizontal) {
                if !sheet.stacksRows {
                    grid
                }
                stacked
            }
            .font(ReviewFont.body)
            .monospacedDigit()
            .padding(.horizontal, sheet.cellInset)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(
                cornerRadius: sheet.radius,
            ))
            Text(verbatim: data.note)
                .font(ReviewFont.callout)
                .foregroundStyle(style.breakdown.secondary)
                .padding(.horizontal, sheet.noteInset)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var grid: some View {
        Grid(
            alignment: .trailing,
            horizontalSpacing: style.breakdown.columnGap,
            verticalSpacing: 0,
        ) {
            GridRow {
                Text("Category").frame(maxWidth: .infinity, alignment: .leading)
                    .frame(minHeight: style.breakdown.headerHeight)
                Text("Files")
                Text("Added")
                Text("Deleted")
            }
            .font(ReviewFont.subheadline.weight(.medium))
            .foregroundStyle(style.breakdown.secondary)
            ForEach(data.rows, id: \.category) { count in
                Divider().gridCellUnsizedAxes(.horizontal)
                row(count)
            }
            Divider().gridCellUnsizedAxes(.horizontal)
            row(data.total).fontWeight(.semibold)
        }
    }

    private func row(_ count: PullChangeCount) -> some View {
        GridRow {
            Text(verbatim: count.category)
                .fontWeight(count.category == "App code" || count == data.total ? .semibold : nil)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(minHeight: style.breakdown.rowHeight)
            Text(count.files, format: .number)
            lineCount(count, added: true)
            lineCount(count, added: false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: count.spokenSummary))
    }

    @ViewBuilder private func lineCount(_ count: PullChangeCount, added: Bool) -> some View {
        let number = added ? count.additions : count.deletions
        if count.onlyBinary {
            Text("—").foregroundStyle(style.breakdown.secondary)
        } else if number == 0 {
            Text("0").foregroundStyle(style.breakdown.secondary)
        } else {
            Text(verbatim: (added ? "+" : "−") + number.formatted())
                .foregroundStyle(added ? style.diff.plus : style.diff.minus)
        }
    }

    private var stacked: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(data.rows + [data.total], id: \.category) { count in
                if count.category != data.rows.first?.category {
                    Divider()
                }
                VStack(alignment: .leading, spacing: style.sidebar.gap) {
                    Text(verbatim: count.category).fontWeight(.semibold)
                    Text(verbatim: count.detail).foregroundStyle(style.breakdown.secondary)
                }
                .padding(.vertical, style.breakdown.noteGap)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(verbatim: count.spokenSummary))
            }
        }
    }
}

extension PullChangeCount {
    fileprivate var onlyBinary: Bool {
        files > 0 && binary == files
    }

    fileprivate var detail: String {
        let fileCount = files == 1 ? "1 file" : "\(files.formatted()) files"
        if onlyBinary {
            return fileCount + ", binary only"
        }
        return "\(fileCount), \(additions.formatted()) added, \(deletions.formatted()) deleted"
    }

    fileprivate var spokenSummary: String {
        "\(category), \(detail)"
    }
}
