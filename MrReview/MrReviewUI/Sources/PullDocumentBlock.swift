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
        DocumentBlock(block: block) { asset in
            guard let service = reader.documents else { throw ReviewClientError.unavailable }
            return try await service.asset(section.id, section.documentSide, asset)
        }
        .frame(maxWidth: style.reader.width, alignment: .leading)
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
