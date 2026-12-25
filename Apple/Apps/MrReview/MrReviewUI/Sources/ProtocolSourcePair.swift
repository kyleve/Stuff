import MrReviewAPI
import SwiftUI

/// Keep the old and new excerpts aligned in a wide window. Each opens its own pinned source.
struct ProtocolSourcePair: View {
    let source: PullViewerSource
    let manifest: PullViewerManifest
    let compare: Bool
    let reader: PullReader
    let open: (PullViewerSource) -> Void
    @Environment(\.horizontalSizeClass) private var size

    @Environment(\.reviewStyle) private var style

    var body: some View {
        if compare, size == .regular,
           let pair = manifest.changes
               .first(where: { $0.oldID == source.id || $0.newID == source.id }),
           let old = manifest.sources.first(where: { $0.id == pair.oldID }),
           let new = manifest.sources.first(where: { $0.id == pair.newID })
        {
            VStack(alignment: .leading) {
                Text(verbatim: pair.status).font(ReviewFont.caption)
                HStack(alignment: .top) {
                    column(old)
                    Divider()
                    column(new)
                }
            }
        } else {
            ProtocolSourceLink(source: source, reader: reader, open: open)
        }
    }

    private func column(_ source: PullViewerSource) -> some View {
        VStack(alignment: .leading) {
            Text(source.side == .old ? "Before" : "After").font(ReviewFont.headline)
            Text(verbatim: source.text).font(style.reader.code).lineLimit(6)
            ProtocolSourceLink(source: source, reader: reader, open: open)
                .buttonStyle(.borderless)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }
}
