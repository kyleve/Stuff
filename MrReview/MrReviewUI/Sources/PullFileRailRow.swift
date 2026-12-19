import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFileRailRow: View {
    let item: PullFileItem
    let maximum: Int
    let active: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.files.rail
        if let file = item.row.file {
            HStack(spacing: 0) {
                FileSizeBar(file: file, maximum: maximum)
                    .opacity(item.row.level == .unimportant ? tokens.mutedOpacity : 1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                FileRailFlags(item: item).frame(width: tokens.indicatorWidth)
            }
            .padding(.leading, tokens.layout.barOrigin)
            .font(tokens.flagFont)
        } else {
            RailFolder(item: item, active: active)
        }
    }
}

private struct FileRailFlags: View {
    let item: PullFileItem
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.files.rail
        VStack(spacing: tokens.flagGap) {
            if item.row.focusCount > 0 {
                Circle().fill(style.mark.tint)
                    .frame(width: tokens.focusDot, height: tokens.focusDot)
            }
            if item.status != nil || item.row.level != .regular {
                FileStateMark(item: item, rail: true)
            }
        }
    }
}

private struct RailFolder: View {
    let item: PullFileItem
    let active: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.files.rail
        HStack(spacing: tokens.layout.gap) {
            FileFolderIcon(open: item.row.expanded, rail: true)
                .overlay(alignment: .bottomTrailing) {
                    if !item.row.expanded {
                        FolderPins(item: item)
                    }
                }
            Spacer(minLength: 0)
            Text(item.row.count, format: .number.notation(.compactName))
                .font(tokens.countFont)
                .foregroundStyle(active ? style.files.tint : style.deck.muted)
                .lineLimit(1)
        }
        .padding(.leading, tokens.layout.offset(item.row.depth))
        .padding(.trailing, tokens.layout.inset)
    }
}

private struct FolderPins: View {
    let item: PullFileItem
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let tokens = style.files.rail
        HStack(spacing: tokens.flagGap) {
            if item.row.critical {
                Rectangle().fill(style.files.critical).rotationEffect(.degrees(45))
                    .frame(width: tokens.focusDot, height: tokens.focusDot)
            }
            if item.row.focusCount > 0 {
                Circle().fill(style.mark.tint).frame(
                    width: tokens.focusDot,
                    height: tokens.focusDot,
                )
            }
        }
        .offset(x: tokens.focusDot, y: tokens.flagGap)
    }
}

private struct FileSizeBar: View {
    let file: PullFile
    let maximum: Int
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if let additions = file.additions, let deletions = file.deletions {
            if additions > 0 || deletions > 0 {
                Canvas { context, size in
                    draw(context, size, CGFloat(additions), CGFloat(deletions))
                }
                .frame(height: style.files.rail.barHeight)
            } else {
                Image(systemSymbol: .arrowRightArrowLeft).foregroundStyle(.secondary)
            }
        } else {
            Image(systemSymbol: file.isImage ? .photo : .doc).foregroundStyle(.secondary)
        }
    }

    private func draw(
        _ context: GraphicsContext,
        _ size: CGSize,
        _ added: CGFloat,
        _ deleted: CGFloat,
    ) {
        let tokens = style.files.rail
        let total = added + deleted
        // Compress the range so an unusually large patch doesn't turn the
        // other files into dots. Preserve each file's addition/deletion ratio.
        let width = min(
            size.width,
            max(tokens.minimumMark, size.width * sqrt(total / CGFloat(max(1, maximum)))),
        )
        let fraction = added / total
        let mark = min(tokens.minimumMark, width / 2)
        let split = fraction == 0 || fraction == 1 ? width * fraction :
            min(width - mark, max(mark, width * fraction))
        let shape = Path(
            roundedRect: CGRect(x: 0, y: 0, width: width, height: size.height),
            cornerRadius: tokens.barRadius,
        )
        var ink = context
        ink.clip(to: shape)
        ink.fill(
            Path(CGRect(x: 0, y: 0, width: split, height: size.height)),
            with: .color(tokens.added),
        )
        ink.fill(
            Path(CGRect(x: split, y: 0, width: width - split, height: size.height)),
            with: .color(tokens.deleted),
        )
        if tokens.differentiate {
            ink.fill(
                Path(CGRect(
                    x: split,
                    y: size.height / 2,
                    width: width - split,
                    height: tokens.minimumMark,
                )),
                with: .color(style.deck.surface),
            )
        }
    }
}
