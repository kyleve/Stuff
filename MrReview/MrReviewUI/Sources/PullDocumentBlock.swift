import MrReviewAPI
import MrReviewCore
import SwiftUI

/// The same renderer serves a complete PR document and a standalone plan.
struct PullDocumentBlock: View {
    let reader: PullReader
    let section: PullFileSection
    let block: ReviewBlock
    @Environment(\.reviewStyle) private var style

    var body: some View {
        DocumentBlock(
            block: block,
            figureReady: { section.pendingFigures.remove(block.id) },
        ) { asset in
            // A reused figure cell has to decode its image again, even when
            // an earlier visit to this same document succeeded.
            section.pendingFigures.insert(block.id)
            guard let service = reader.documents else { throw ReviewClientError.unavailable }
            return try await service.asset(section.id, section.documentSide, asset)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(maxWidth: style.reader.width)
        .padding(.horizontal, style.reader.inset)
        .padding(.top, style.reader.spacing)
        .padding(
            .bottom,
            section.document?.page.blocks.last?.id == block.id ? style.reader.inset : 0,
        )
        .frame(maxWidth: .infinity)
        .background(style.reader.paper)
        .environment(\.openURL, OpenURLAction { reader.follow($0, from: section) })
    }
}
