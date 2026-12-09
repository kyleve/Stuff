import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct DiscussionDetail: View {
    let reader: DiscussionReader
    let item: DiscussionItem
    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        List {
            if let display = reader.display,
               let page = ReviewDestination(url: display.link(
                   reader.reviewID,
                   association: reader.association,
               ))
            {
                if reader.index[item] != nil || reader.earlierIndex[item] != nil {
                    Button("Show passage") {
                        reader.showPassage(item)
                        if width == .compact {
                            reader.presented = false
                        }
                    }
                }
                ShareLink(item: item.link(from: page)) { Label(
                    "Share review link",
                    systemSymbol: .link,
                ) }
            }
            switch item {
                case let .thread(id):
                    if let thread = reader.discussion?.threads.first(where: { $0.id == id }) {
                        ThreadDetail(reader: reader, thread: thread)
                    } else {
                        unavailable
                    }
                case let .note(id):
                    if let note = reader.discussion?.guidance.first(where: { $0.id == id }) {
                        GuidanceDetail(reader: reader, note: note)
                    } else {
                        unavailable
                    }
            }
        }
        .navigationTitle("Current discussion")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await reader.reload() }
    }

    private var unavailable: some View {
        Text("This item is unavailable in the shared plan. Refresh or check the review link.")
    }
}

struct OriginalPassage: View {
    let reader: DiscussionReader
    let context: DiscussionContext
    let detached: Bool

    var body: some View {
        Section("Original passage") {
            if detached {
                Text("Needs placement in this version")
            }
            Text(context.anchor.page + " · " + context.anchor.versionLabel).font(.caption)
            if let heading = context.heading {
                Text(heading).font(.headline)
            }
            PlacementPreview(anchor: context.anchor, source: context.excerpt)
            if let asset = context.asset {
                ReviewFigure(block: ReviewBlock(
                    id: context.anchor.blockID,
                    kind: .figure,
                    source: context.excerpt,
                    line: 1,
                    endLine: 1,
                    assetID: asset.id,
                    text: context.caption ?? asset.path,
                )) { _ in
                    try await reader.session.evidence(reader.reviewID, digest: asset.digest)
                }.id(asset.digest)
            }
        }
    }
}
