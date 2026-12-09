import MrReviewAPI
import SwiftUI

struct PullPreviewSummary: View {
    let metadata: PullMetadata
    let loaded: Int
    let total: Int
    let file: PullFile?
    let text: String?
    let failure: String?
    let retry: () -> Void

    var body: some View {
        Text(verbatim: metadata.summary.title).font(.title2.bold())
        Text("Preview · \(loaded) of \(total) files loaded")
        if let failure {
            Text(failure)
            Button("Retry", action: retry)
        } else {
            ProgressView("Loading the rest of the comparison")
        }
        if let body = metadata.body {
            Text(verbatim: body).lineLimit(4)
        }
        if let file {
            Text(verbatim: file.path).font(.headline)
            if let text {
                Text(verbatim: text).font(.body.monospaced()).textSelection(.enabled)
            }
        }
    }

    static func excerpt(_ patch: PullPatch) -> String {
        patch.issue ?? patch.lines.prefix(80).map { line in
            let marker = switch line.kind {
                case .addition: "+"
                case .deletion: "-"
                default: " "
            }
            return marker + line.text
        }.joined(separator: "\n")
    }
}

#if DEBUG
    struct PartialComparisonExample: View {
        @Environment(\.reviewStyle) private var style

        var body: some View {
            let example = PullRuleExample()
            let metadata = example.review.metadata
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: style.reader.spacing) {
                        PullPreviewSummary(
                            metadata: metadata,
                            loaded: 256,
                            total: 312,
                            file: example.file,
                            text: PullPreviewSummary.excerpt(example.patch),
                            failure: "The connection to the mini was interrupted. Retry to load the remaining files.",
                            retry: {},
                        )
                    }
                    .padding(style.diff.margin)
                }
                .navigationTitle("#\(metadata.summary.id.number)")
                .navigationBarTitleDisplayMode(.inline)
            }.reviewRoot()
        }
    }

    #Preview("Partial comparison") { PartialComparisonExample() }
#endif
