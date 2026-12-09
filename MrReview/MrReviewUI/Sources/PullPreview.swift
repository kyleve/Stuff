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
                PullPreviewSummary(
                    metadata: start.metadata,
                    loaded: start.page.files.count,
                    total: start.page.total,
                    file: file,
                    text: text,
                    failure: failure,
                    retry: retry,
                )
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
                text = PullPreviewSummary.excerpt(patch)
            } catch {
                if !Task.isCancelled {
                    text = explanation(error)
                }
            }
        }
    }
}
