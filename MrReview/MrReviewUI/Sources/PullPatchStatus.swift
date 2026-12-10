import MrReviewAPI
import SFSafeSymbols
import SwiftUI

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
            } else if reader.section(file.id)?.patch == nil {
                ProgressView("Loading changes").frame(minHeight: 100)
            } else if reader.section(file.id)?.projection?.rows.isEmpty == true {
                Text("No text edits in this file.")
            }
            if let reasons = reader.section(file.id)?.projection?.missing, !reasons.isEmpty {
                Text("Focus outside loaded context").bold()
                Text(verbatim: reasons.joined(separator: "\n"))
            }
            if reader.section(file.id)?.patch != nil {
                Button("More context", systemSymbol: .arrowUpAndDown) { reader.retry(
                    file.id,
                    more: true,
                ) }
                .diffPill()
                .accessibilityHint("Load more unchanged lines from the server")
                .disabled((reader.section(file.id)?.context ?? 3) >= 100_000)
            }
        }.padding(style.diff.margin).font(ReviewFont.callout)
    }
}
