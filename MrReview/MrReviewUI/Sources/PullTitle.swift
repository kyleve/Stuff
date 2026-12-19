import MrReviewAPI
import SFSafeSymbols
import SwiftUI

/// A partial comparison and its final diff use the same title and byline.
struct PullTitle: View {
    let summary: PullSummary
    let files: Int?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let subject = ReviewSubject(summary.title)
        VStack(alignment: .leading, spacing: style.diff.signatureGap) {
            PullSignature(summary: summary, subject: subject, files: files)
            Text(verbatim: subject.title)
                .font(style.reader.type.reviewTitle)
                .foregroundStyle(style.deck.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: style.reader.width, alignment: .leading)
    }
}

private struct PullSignature: View {
    let summary: PullSummary
    let subject: ReviewSubject
    let files: Int?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let type = Text(verbatim: subject.kind).fontWeight(.semibold)
            .foregroundStyle(style.sidebar.link)
        let details = [
            subject.scope,
            "\(summary.id.repository) #\(summary.id.number)",
            summary.draft ? "Draft" : summary.state.capitalized,
            files.map { "\($0.formatted()) \($0 == 1 ? "file" : "files")" },
        ].compactMap(\.self).joined(separator: " · ")
        HStack(alignment: .firstTextBaseline, spacing: style.diff.headingGap) {
            Image(systemSymbol: .arrowTriangleheadBranch).accessibilityHidden(true)
            Text("\(type) · \(details)")
        }
        .font(ReviewFont.subheadline)
        .foregroundStyle(style.deck.muted)
    }
}
