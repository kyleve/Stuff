import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct DiscussionDetail: View {
    let reader: DiscussionReader
    let item: DiscussionItem
    @Environment(\.horizontalSizeClass) private var width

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
                    } else {
                        unavailable
                    }
            }
        }
        .navigationTitle("Discussion")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .primaryAction) { actions } }
        .refreshable { await reader.reload() }
    }

    @ViewBuilder private var actions: some View {
        if let display = reader.display,
           let page = ReviewDestination(url: display.link(
               reader.reviewID,
               association: reader.association,
           ))
        {
            Menu {
                if reader.index[item] != nil || reader.earlierIndex[item] != nil {
                    Button("Show passage") {
                        reader.showPassage(item)
                        if width == .compact {
                            reader.presented = false
                        }
                    }
                }
                ShareLink(item: item.link(from: page)) {
                    Label("Share review link", systemSymbol: .link)
                }
            } label: { Label("Discussion actions", systemSymbol: .ellipsis) }
        }
    }

    private var unavailable: some View {
        List {
            Text("This item is unavailable in the shared plan. Refresh or check the review link.")
        }
    }
}

struct OriginalPassage: View {
    let reader: DiscussionReader
    let context: DiscussionContext
    let detached: Bool

    var body: some View {
        VStack(alignment: .leading) {
            if detached {
                Text("Needs placement in this version")
            }
            Text(context.anchor.page + " · " + context.anchor.versionLabel)
                .font(ReviewFont.caption).foregroundStyle(.secondary)
            if let heading = context.heading {
                Text(heading).font(ReviewFont.headline)
            }
            PlacementPreview(
                anchor: context.anchor,
                source: context.excerpt,
                code: context.kind == .code,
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
