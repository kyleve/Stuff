import MrReviewAPI
import MrReviewCore
import SwiftUI

/// Deliberately separate from PullReader. An incomplete inventory has no
/// reliable file counts for progress, navigation, marks or submission.
struct PullPreview: View {
    let session: ReviewSession
    let start: PullReviewStart
    let descriptionState: ReviewProseState
    let target: String?
    let failure: String?
    let retry: () -> Void
    @State private var excerpt: PullPatch?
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
                    descriptionState: descriptionState,
                    mergeBase: start.mergeBase,
                    loaded: start.page.files.count,
                    total: start.page.total,
                    file: file,
                    excerpt: excerpt,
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
                excerpt = PullPatch(
                    file: patch.file,
                    lines: Array(patch.lines.prefix(80)),
                    issue: patch.issue,
                )
            } catch {
                if !Task.isCancelled {
                    excerpt = PullPatch(file: file, lines: [], issue: explanation(error))
                }
            }
        }
    }
}
