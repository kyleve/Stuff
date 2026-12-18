import BroadwayUI
import SwiftUI

struct PullFileButton: View {
    let row: PullFileTree.Row
    let reader: PullReader
    let current: String?
    let path: [PullFileTree.Folder]
    let rail: Bool
    let searching: Bool
    let scrolling: Bool
    let activate: () -> Void

    @Environment(\.localProgress) private var local
    @State private var preview: BTooltipTarget<Inspection>?

    private enum Inspection: Equatable {
        case hover
        case held
    }

    var body: some View {
        let item = PullFileItem(row, reader: reader, local: local)
        let active = current.map(row.contains) == true
        let selected = active && !row.expanded
        Button {
            preview = nil
            activate()
        } label: {
            FileListLabel(
                item: item,
                path: path,
                maximum: reader.fileTree.maximumChanges,
                rail: rail,
                selected: selected,
                active: active,
                searching: searching,
            )
        }
        .buttonStyle(.plain)
        .disabled(searching && row.folder != nil)
        .accessibilityLabel(Text(verbatim: item.path))
        .accessibilityValue(Text(verbatim: item.summary))
        .accessibilityAddTraits(selected ? .isSelected : [])
        // Only consume the press that opened the preview. The next tap on
        // this same row still selects it, even while the tooltip is visible.
        .highPriorityGesture(LongPressGesture().onEnded { _ in preview = .init(selection: .held) })
        .onHover { inside in
            if preview?.selection != .held {
                preview = inside && !scrolling ? .init(selection: .hover) : nil
            }
        }
        .tooltip(target: $preview) { _ in
            PullFileTooltip(item: item, local: local) { preview = nil }
        }
        .onChange(of: scrolling) { preview = nil }
        .onChange(of: rail) { preview = nil }
    }
}

private struct FileListLabel: View {
    let item: PullFileItem
    let path: [PullFileTree.Folder]
    let maximum: Int
    let rail: Bool
    let selected: Bool
    let active: Bool
    let searching: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let layout = style.files[rail: rail]
        let height = layout.row + (item.row.folder == nil ? 0 : layout.folderExtra)
        Group {
            if rail {
                PullFileRailRow(item: item, maximum: maximum, active: active)
            } else {
                PullFileTreeRow(item: item, selected: selected, searching: searching)
            }
        }
        .frame(maxWidth: .infinity, minHeight: height, alignment: .leading)
        .contentShape(.rect)
        .background(PullFileGuides(row: item.row, path: path, rail: rail, selected: selected))
    }
}
