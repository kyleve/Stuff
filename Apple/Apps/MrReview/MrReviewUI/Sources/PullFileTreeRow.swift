import SFSafeSymbols
import SwiftUI

struct PullFileTreeRow: View {
    let item: PullFileItem
    let selected: Bool
    let searching: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.files.tree
        let layout = style.files.stacked ? AnyLayout(VStackLayout(
            alignment: .leading,
            spacing: tokens.gap,
        )) :
            AnyLayout(HStackLayout(spacing: tokens.gap))
        layout {
            FileTreeName(item: item, selected: selected, searching: searching)
            if !style.files.stacked {
                Spacer(minLength: 0)
            }
            FileTreeDetails(item: item)
        }
        .padding(.leading, tokens.offset(item.row.depth))
        .padding(.trailing, tokens.inset)
        .padding(.vertical, style.files.stacked ? tokens.inset : 0)
        .font(style.files.label)
    }
}

private struct FileTreeName: View {
    let item: PullFileItem
    let selected: Bool
    let searching: Bool
    @Environment(\.reviewStyle) private var style

    private var ink: Color {
        if selected {
            return style.files.tint
        }
        return item.row.level == .unimportant ? style.deck.muted : style.deck.ink
    }

    var body: some View {
        let row = item.row
        HStack(spacing: style.files.tree.gap) {
            if row.folder != nil {
                FileFolderIcon(open: row.expanded, rail: false, searching: searching)
            } else {
                FileStateMark(item: item, rail: false)
                    .frame(width: style.files.tree.icon)
            }
            Text(verbatim: item.title)
                .truncationMode(.middle).lineLimit(style.files.stacked ? nil : 1)
                .fontWeight(selected || row.folder != nil || row.critical ? .semibold : .regular)
                .foregroundStyle(ink)
            if row.file != nil, row.focusCount > 0 {
                FileFocusCount(count: row.focusCount)
            }
        }
    }
}

private struct FileTreeDetails: View {
    let item: PullFileItem
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(spacing: style.files.tree.gap) {
            if item.row.folder != nil {
                if !item.row.expanded {
                    if item.row.critical {
                        FileCriticalMark()
                    }
                    if item.row.focusCount > 0 {
                        FileFocusCount(count: item.row.focusCount)
                    }
                }
                Text(item.row.count, format: .number)
                    .frame(minWidth: style.files.numberWidth, alignment: .trailing)
                    .foregroundStyle(style.deck.muted)
            } else {
                if item.row.critical, item.status != nil {
                    FileCriticalMark()
                }
                FileChanges(item: item)
            }
        }
        .font(style.files.detail)
        .layoutPriority(1)
    }
}

private struct FileFocusCount: View {
    let count: Int
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(spacing: style.files.rail.flagGap) {
            Image(systemSymbol: .scope)
            Text(count, format: .number)
        }
        .foregroundStyle(style.mark.tint)
        .font(style.files.detail)
        .fixedSize()
    }
}

struct FileFolderIcon: View {
    let open: Bool
    let rail: Bool
    var searching = false
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.files[rail: rail]
        HStack(spacing: tokens.gap) {
            Image(systemSymbol: open ? .chevronDown : .chevronForward)
                .font(.system(size: tokens.chevron, weight: .medium))
                .foregroundStyle(style.deck.muted)
                .frame(width: tokens.chevron)
                .opacity(searching ? 0 : 1)
            Image(systemSymbol: .folder)
                .font(.system(size: tokens.icon))
                .foregroundStyle(style.files.tint)
        }
    }
}

struct FileStateMark: View {
    let item: PullFileItem
    let rail: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if item.row.critical, rail || item.status == nil {
            FileCriticalMark()
        } else {
            Image(systemSymbol: item.symbol)
                .foregroundStyle(item.status == .checkmarkCircle ? style.strip.reviewed : style.deck
                    .muted)
        }
    }
}
