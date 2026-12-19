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
    @State private var colors: SyntaxLines?
    @Environment(\.reviewSyntax) private var syntax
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
                    syntax: colors,
                    failure: failure,
                    retry: retry,
                )
                ForEach(start.page.files) { file in
                    Text(verbatim: file.path)
                }
            }
            .padding(style.diff.margin)
        }
        .task(id: file) {
            colors = nil
            excerpt = nil
            guard let file, !file.isImage else { return }
            do {
                let patch = try await session.previewPatch(start, file: file)
                guard !Task.isCancelled else { return }
                excerpt = PullPatch(
                    file: patch.file,
                    lines: Array(patch.lines.prefix(80)),
                    issue: patch.issue,
                    oldCodeLines: patch.oldCodeLines,
                    newCodeLines: patch.newCodeLines,
                )
                guard patch.issue == nil, file.supportsSyntax, let syntax else { return }
                let target = PullRead(
                    id: start.metadata.summary.id,
                    registration: start.repository.registration,
                    comparison: start.page.request.comparison,
                    fileID: file.id,
                )
                if let lines = await syntax.lines(target, context: 3), !Task.isCancelled {
                    colors = lines
                }
            } catch {
                if !Task.isCancelled {
                    excerpt = PullPatch(file: file, lines: [], issue: explanation(error))
                }
            }
        }
    }
}
