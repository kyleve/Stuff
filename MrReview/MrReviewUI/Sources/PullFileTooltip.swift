import SFSafeSymbols
import SwiftUI

struct PullFileTooltip: View {
    let item: PullFileItem
    let local: LocalProgress?
    let close: () -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ViewThatFits(in: .vertical) {
            tooltip.fixedSize(horizontal: false, vertical: true)
            ScrollView { tooltip }
        }
        .padding(style.files.tooltipInset)
    }

    private var tooltip: some View {
        VStack(alignment: .leading, spacing: style.files.tree.gap) {
            HStack(alignment: .top) {
                Text(verbatim: item.title).font(ReviewFont.headline)
                Spacer()
                Button("Close", systemSymbol: .xmarkCircleFill, action: close)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
            if item.title != item.path {
                Text(verbatim: item.path).foregroundStyle(.secondary)
            }
            if let note = item.note {
                Text(verbatim: note)
            }
            if item.row.folder != nil, let local {
                Text("\(item.changes) · \(item.row.reviewed(in: local)) reviewed")
            } else {
                FileChanges(item: item)
            }
            FileInspectionStatus(item: item)
        }
        .font(style.files.label)
    }
}

private struct FileInspectionStatus: View {
    let item: PullFileItem
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let layout = style.files.stacked ? AnyLayout(VStackLayout(alignment: .leading)) :
            AnyLayout(HStackLayout())
        layout {
            if let level = item.level {
                Text(verbatim: level)
                    .foregroundStyle(item.row.critical ? style.files.critical : style.deck.ink)
            }
            if let focus = item.focus {
                Label(focus, systemSymbol: .scope).foregroundStyle(style.mark.tint)
            }
            if let progress = item.progress {
                Text(verbatim: progress).foregroundStyle(style.deck.muted)
            }
        }
        .font(style.files.detail)
    }
}
