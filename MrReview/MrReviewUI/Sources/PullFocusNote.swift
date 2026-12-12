import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFocusNote: View {
    let reason: String
    let summary: PullSummary
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.mark.badgeInset) {
            Label("Focus", systemSymbol: .scope)
                .font(style.mark.label)
                .foregroundStyle(style.mark.tint)
            PullFocusText(reason: reason, summary: summary)
        }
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
