import MrReviewAPI
import MrReviewCore
import SwiftUI

/// Deliberately separate from PullReader. An incomplete inventory has no
/// reliable file counts for progress, navigation, marks or submission.
struct PullPreview: View {
    let session: ReviewSession
    let start: PullReviewStart
    let target: String?
    let failure: String?
    let retry: () -> Void
    @State private var text: String?
    @Environment(\.reviewStyle) private var style

    private var file: PullFile? {
        if let target {
            return start.page.files.first { $0.id == target }
        }
        return start.page.files.first
    }

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: style.reader.spacing) {
                Text(verbatim: start.metadata.summary.title).font(.title2.bold())
                Text("Preview · \(start.page.files.count) of \(start.page.total) files loaded")
                if let failure {
                    Text(failure)
                    Button("Retry", action: retry)
                } else {
                    ProgressView("Loading the rest of the comparison")
                }
                if let body = start.metadata.body {
                    Text(verbatim: body).lineLimit(4)
                }
                if let file {
                    Text(verbatim: file.path).font(.headline)
                    if let text {
                        Text(verbatim: text).font(.body.monospaced()).textSelection(.enabled)
                    }
                }
                ForEach(start.page.files) { file in
                    Text(verbatim: file.path)
                }
            }
            .padding(style.diff.margin)
        }
        .task {
            guard let file, !file.isImage else { return }
            do {
                let patch = try await session.previewPatch(start, file: file)
                guard !Task.isCancelled else { return }
                text = patch.issue ?? patch.lines.prefix(80).map { line in
                    let marker = switch line.kind {
                        case .addition: "+"
                        case .deletion: "-"
                        default: " "
                    }
                    return marker + line.text
                }.joined(separator: "\n")
            } catch {
                if !Task.isCancelled {
                    text = explanation(error)
                }
            }
        }
    }
}
