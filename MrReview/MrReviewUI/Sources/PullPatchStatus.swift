import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullPatchStatus: View {
    let reader: PullReader
    let file: PullFile

    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading) {
            if let problem = reader.errors[file.id] ?? reader.patches[file.id]?.issue {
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
            } else if reader.patches[file.id] == nil {
                ProgressView("Loading changes").frame(minHeight: 100)
            } else if reader.projections[file.id]?.rows.isEmpty == true {
                Text("No text edits in this file.")
            }
            if let reasons = reader.projections[file.id]?.missing, !reasons.isEmpty {
                Text("Focus outside loaded context").bold()
                Text(verbatim: reasons.joined(separator: "\n"))
            }
            if reader.patches[file.id] != nil {
                Button("More context", systemSymbol: .arrowUpAndDown) { reader.retry(
                    file.id,
                    more: true,
                ) }
                .diffPill()
                .accessibilityHint("Load more unchanged lines from the server")
                .disabled((reader.contexts[file.id] ?? 3) >= 100_000)
            }
        }.padding(style.diff.margin).font(.callout)
    }
}
