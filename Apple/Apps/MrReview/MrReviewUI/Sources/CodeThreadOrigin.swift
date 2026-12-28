import MrReviewAPI
import SwiftUI

struct CodeThreadOrigin: View {
    let reader: PullReader
    let code: CodeReader
    let thread: CodeThread
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.conversation.detailSpacing) {
            if let anchor = code.anchor(for: thread) {
                SourceDetails(reader: reader, anchor: anchor, status: thread.status) {
                    OriginalCode(thread: thread)
                }
            } else {
                ThreadPlacementNotice(thread: thread)
                OriginalCode(thread: thread)
            }
        }
    }
}

private struct OriginalCode: View {
    let thread: CodeThread

    var body: some View {
        VStack(alignment: .leading) {
            Text(verbatim: thread.path).font(ReviewFont.subheadline).textSelection(.enabled)
            if let lines = thread.originalLines {
                Text("Original lines \(lines.lowerBound)–\(lines.upperBound)")
                    .font(ReviewFont.caption)
            }
            if let commit = thread.originalCommit {
                Text("Original commit \(commit)").font(ReviewFont.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
            CodeQuote(text: thread.quote)
        }
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ThreadPlacementNotice: View {
    let thread: CodeThread

    var body: some View {
        Text(thread.status).font(ReviewFont.caption.weight(.semibold))
        Text("No exact placement in this comparison. The original discussion stays on GitHub.")
            .font(ReviewFont.callout)
    }
}
