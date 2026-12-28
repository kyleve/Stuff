import MrReviewAPI
import SwiftUI

struct PlanThreadOrigin: View {
    let reader: DiscussionReader
    let thread: ReviewThread
    @Environment(\.reviewStyle) private var style
    @Environment(\.revealReview) private var revealReview

    var body: some View {
        VStack(alignment: .leading, spacing: style.conversation.spacing) {
            let source = placement
            let status = thread.resolved ? "Resolved" : "Open"
            if let source {
                DiscussionSource(title: source.page, status: status) {
                    reader.showPassage(.thread(thread.id))
                    revealReview?()
                }
                .sourceSurface()
            } else {
                Text("Plan thread · " + status).font(ReviewFont.caption).foregroundStyle(.secondary)
            }
            if let original = thread.events.first?.context {
                OriginalPassage(
                    reader: reader,
                    context: original,
                    detached: thread.placement == nil,
                    shownPage: source?.page,
                )
            }
        }
    }

    private var placement: DiscussionAnchor? {
        let item = DiscussionItem.thread(thread.id)
        guard let version = reader.viewedVersion(for: thread) else { return nil }
        return [reader.index[item], reader.earlierIndex[item]]
            .compactMap(\.self).first { $0.version == version }
    }
}
