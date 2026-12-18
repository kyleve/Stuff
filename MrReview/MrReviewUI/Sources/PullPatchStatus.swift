import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFileActivity: View {
    let reader: PullReader
    let file: PullFile

    var body: some View {
        let section = reader.section(file.id)
        let checking = reader.rulesPending(file.id)
        let loading = !file.isImage && !reader.isHidden(file.id) && !reader
            .hidesArchive(file.id) && !reader.readsDocument(file.id) &&
            section?.issue == nil && (section?.patch == nil || section?.request != nil)
        // Keep the same footprint while the header settles, including the
        // last few points that can otherwise wrap the controls to a new line.
        Image(systemSymbol: .arrowUpAndDown)
            .hidden()
            .overlay {
                if checking || loading {
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel(loading ? "Loading changes" : "Checking review rules")
                }
            }
            .task(id: checking) {
                if checking {
                    await reader.readRules(file.id)
                }
            }
    }
}

struct PullPatchStatus: View {
    let reader: PullReader
    let file: PullFile

    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading) {
            if let problem = reader.section(file.id)?.issue ?? reader.section(file.id)?.patch?
                .issue
            {
                Text(verbatim: problem)
                if let url = reader.source(file, side: .old) {
                    Link(
                        "Before on GitHub",
                        destination: url,
                    )
                }
                if let url = reader.source(file, side: .new) {
                    Link(
                        "After on GitHub",
                        destination: url,
                    )
                }
                Button("Retry") { reader.retry(file.id) }
            } else if reader.section(file.id)?.projection?.rows.isEmpty == true {
                Text("No text edits in this file.")
            }
            if let reasons = reader.section(file.id)?.projection?.missing, !reasons.isEmpty {
                Text("Focus outside loaded context").bold()
                ForEach(reasons.indices, id: \.self) { i in
                    PullFocusText(reason: reasons[i], summary: reader.review.metadata.summary)
                }
            }
            if reader.section(file.id)?.patch != nil || reader.section(file.id)?.issue == nil {
                Button("More context", systemSymbol: .arrowUpAndDown) { reader.retry(
                    file.id,
                    more: true,
                ) }
                .diffPill()
                .accessibilityHint("Load more unchanged lines from the server")
                .disabled(reader.section(file.id)?
                    .patch == nil || (reader.section(file.id)?.context ?? 3) >= 100_000)
            }
        }
        .padding(.horizontal, style.diff.margin)
        .padding(.vertical, style.diff.headingGap)
        .font(ReviewFont.callout)
    }
}
