import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct DiscussionDetail: View {
    let reader: DiscussionReader
    let item: DiscussionItem

    var body: some View {
        Group {
            switch item {
                case let .thread(id):
                    if let thread = reader.discussion?.threads.first(where: { $0.id == id }) {
                        ThreadDetail(reader: reader, thread: thread)
                    } else {
                        unavailable
                    }
                case let .note(id):
                    if let note = reader.discussion?.guidance.first(where: { $0.id == id }) {
                        List { GuidanceDetail(reader: reader, note: note) }
                            .conversationList()
                    } else {
                        unavailable
                    }
            }
        }
        .refreshable { await reader.reload() }
    }

    private var unavailable: some View {
        List {
            Text("This item is unavailable in the shared plan. Refresh or check the review link.")
        }
        .conversationList()
    }
}

struct PlanDiscussionActions: View {
    let reader: DiscussionReader
    let item: DiscussionItem
    @Environment(\.revealReview) private var revealReview

    private var page: ReviewDestination? {
        guard let display = reader.display else { return nil }
        return ReviewDestination(url: display.link(
            reader.reviewID,
            association: reader.association,
        ))
    }

    var body: some View {
        if let page {
            Menu {
                if reader.index[item] != nil || reader.earlierIndex[item] != nil {
                    Button("Show passage") {
                        reader.showPassage(item)
                        revealReview?()
                    }
                }
                ShareLink(item: item.link(from: page)) {
                    Label("Share review link", systemSymbol: .link)
                }
            } label: { Label("Discussion actions", systemSymbol: .ellipsis) }
        }
    }
}

struct OriginalPassage: View {
    let reader: DiscussionReader
    let context: DiscussionContext
    let detached: Bool
    var shownPage: String?

    private var location: String {
        let anchor = context.anchor
        if shownPage?.utf8.elementsEqual(anchor.page.utf8) == true {
            return anchor.versionLabel
        }
        return anchor.page + " · " + anchor.versionLabel
    }

    var body: some View {
        VStack(alignment: .leading) {
            if detached {
                Text("Needs placement in this version")
            }
            if let heading = context.heading {
                Text(heading).font(ReviewFont.headline)
            }
            PlacementPreview(
                anchor: context.anchor,
                source: context.excerpt,
                code: context.kind == .code,
                location: location,
            )
            if let asset = context.asset {
                figure(asset)
            }
        }
    }

    private func figure(_ asset: ReviewAsset) -> some View {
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
