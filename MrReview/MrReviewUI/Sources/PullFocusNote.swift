import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFocusNote: View {
    let reason: String
    let summary: PullSummary
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.mark.badgeInset) {
            Label("Review focus", systemSymbol: .scope)
                .font(style.mark.label)
                .foregroundStyle(style.mark.tint)
            PullFocusText(reason: reason, summary: summary)
        }
        .padding(.vertical, style.mark.inset)
        .padding(.horizontal, style.diff.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.mark.fill)
    }
}

struct PullFocusText: View {
    let reason: String
    let summary: PullSummary
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ReviewProseBlocks(
            document: ReviewMarkdown(reason, links: .pull(summary), standaloneItem: true),
            compact: false,
        )
        .frame(maxWidth: style.reader.width, alignment: .leading)
    }
}

#if DEBUG
    #Preview("Review focus") { PullSnapshots.snapshotPreviews }
#endif
