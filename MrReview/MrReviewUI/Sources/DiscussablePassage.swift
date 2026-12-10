import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PassageDiscussion {
    let reader: DiscussionReader
    let target: DiscussionTarget
    let marks: [DiscussionMark]
}

/// Keep the action on the exact rendered side, including deleted figures.
/// Markers stay individually reachable when several ranges overlap or a
/// Markdown transformation prevents drawing an exact inline highlight.
struct DiscussablePassage<Content: View>: View {
    let pageID: String
    let block: ReviewBlock
    var earlierSide = false
    var sharedEarlierBlock: String?
    @ViewBuilder let content: () -> Content
    @Environment(\.discussionReader) private var reader
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if let reader, let target = reader.target(
            pageID: pageID,
            block: block,
            earlierSide: earlierSide,
        ) {
            let marks = marks(reader, target)
            let passage = PassageDiscussion(reader: reader, target: target, marks: marks)
            HStack(alignment: .top) {
                content()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.passageDiscussion, passage)
                    .background(marks.contains { $0.selection == nil } ? style.discussion
                        .fill : .clear)
                VStack(spacing: 0) {
                    ForEach(marks) { mark in
                        MarginMark(mark: mark, reader: reader)
                    }
                    if reader.summary != nil {
                        PassageMenu(passage: passage)
                    }
                }
            }
        } else {
            content()
        }
    }

    private func marks(_ reader: DiscussionReader, _ target: DiscussionTarget) -> [DiscussionMark] {
        let index = earlierSide ? reader.earlierIndex : reader.index
        let page = target.anchor.page
        var result = index.marks(page: page, block: block.id)
        if let sharedEarlierBlock {
            let visible = Set(result.map(\.id))
            result += reader.earlierIndex.marks(page: page, block: sharedEarlierBlock)
                .filter { !visible.contains($0.id) }
        }
        return result
    }
}

private struct MarginMark: View {
    let mark: DiscussionMark
    let reader: DiscussionReader
    @Environment(\.reviewStyle) private var style

    private var symbol: SFSymbol {
        switch mark.id {
            case .thread: .bubbleLeftFill
            case .note: .bookmarkFill
        }
    }

    var body: some View {
        let active = reader.selected == mark.id
        Button {
            reader.open(mark.id, reveal: false, version: mark.anchor.version)
        } label: {
            Label(mark.label, systemSymbol: symbol)
                .labelStyle(.iconOnly)
                .padding(style.mark.badgeInset)
                .background(
                    active ? style.discussion.selectedFill : style.discussion.fill,
                    in: .rect(cornerRadius: style.reader.radius),
                )
                .frame(minWidth: style.mark.actionSize, minHeight: style.mark.actionSize)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(mark.label)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

private struct PassageMenu: View {
    let passage: PassageDiscussion
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let name = passage.target.name
        Menu {
            if passage.reader.picking {
                Button("Attach here") { choose(false) }
            } else {
                Button("Comment on this \(name)") { choose(false) }
                Button("Add guidance") { choose(true) }
            }
        } label: {
            Label("Discuss \(name)", systemSymbol: .plusBubble)
                .labelStyle(.iconOnly)
                .font(ReviewFont.callout)
                .foregroundStyle(.secondary)
                .frame(minWidth: style.mark.actionSize, minHeight: style.mark.actionSize)
                .contentShape(.rect)
        }
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .help("Discuss \(name)")
        .accessibilityHint(
            "Line from \(passage.target.anchor.page), \(passage.target.excerpt.prefix(80))",
        )
    }

    private func choose(_ guidance: Bool) {
        passage.reader.choose(passage.target, selection: nil, guidance: guidance)
    }
}
