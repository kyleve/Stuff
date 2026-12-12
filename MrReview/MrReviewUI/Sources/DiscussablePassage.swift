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
                PassageMenu(passage: passage)
            }
        } else {
            content().padding(
                .trailing,
                reader == nil ? 0 : style.mark.actionSize + style.reader.paragraphSpacing,
            )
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
