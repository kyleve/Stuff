import MrReviewAPI
import SwiftUI
#if DEBUG
    import BroadwayUI
#endif

/// Each reply draft belongs to one thread, even when several threads share
/// a line. Keep independent versions separate until the owner submits them.
struct InlineComments: View {
    let reader: PullReader
    let code: CodeReader
    let marks: [CodeMark]
    @Environment(\.reviewStyle) private var style

    var body: some View {
        ForEach(marks) { mark in
            switch mark.kind {
                case let .thread(thread):
                    InlineThread(
                        reader: reader,
                        code: code,
                        thread: thread,
                        replies: replies(to: thread),
                    )
                    .inlineSurface()
                case let .draft(draft) where draft.threadID == nil:
                    InlineDraft(code: code, draft: draft).inlineSurface()
                case .draft, .question: EmptyView()
            }
        }
        .font(ReviewFont.body)
        .environment(\.conversationFont, style.conversation.message)
        .environment(\.reviewMarkdownLinks, .pull(reader.review.metadata.summary))
    }

    private func replies(to thread: CodeThread) -> [CodeDraft] {
        marks.compactMap { mark in
            guard case let .draft(draft) = mark.kind,
                  draft.threadID == thread.id else { return nil }
            return draft
        }
    }
}

extension View {
    fileprivate func inlineSurface() -> some View {
        modifier(InlineSurface())
    }
}

private struct InlineSurface: ViewModifier {
    @Environment(\.reviewStyle) private var style

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: style.reader.width, alignment: .leading)
            .padding(.horizontal, style.conversation.surfaceInset)
            .background(
                style.conversation.fill,
                in: RoundedRectangle(cornerRadius: style.conversation.sourceRadius),
            )
            .padding(.horizontal, style.diff.margin)
            .padding(.vertical, style.conversation.spacing)
    }
}

struct InlineDraft: View {
    let code: CodeReader
    let draft: CodeDraft
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: style.conversation.spacing) {
                Text(verbatim: label).font(style.conversation.label)
                Spacer(minLength: 0)
                Button(draft.threadID == nil ? "Edit draft" : "Edit reply") {
                    code.edit(draft.anchor, thread: draft.threadID, saved: draft)
                }
                .buttonStyle(DiscussionActionStyle())
            }
            ReviewProse(source: draft.publicationBody)
                .environment(\.reviewSyntax, nil)
                .environment(\.reviewMarkdownLinks, .pull(draft.anchor))
                .padding(.bottom, style.conversation.surfaceInset)
        }
    }

    private var label: String {
        guard draft.threadID == nil else { return "Private reply" }
        guard let side = draft.anchor.side,
              let lines = draft.anchor.lines else { return "Private file draft" }
        return "Private draft · " + side.lineLabel(lines)
    }
}

#if DEBUG
    @MainActor
    enum InlineCommentsExample {
        static func view() -> some View {
            let sample = CodeExample()
            let patch = PullRuleExample().patch
            let reader = PullReader(sample.review, discussion: sample.service)
            reader.display(patch)
            let answer = CodeMessage(
                id: "answer",
                author: "Sam",
                mine: false,
                body: "The existing snapshots passed at the **default** text size.",
                url: sample.scope.id.url,
                updated: "Today",
                reviewID: nil,
                replyTo: "first",
                state: nil,
            )
            reader.code?.state = sample.state([sample.draft], threads: [
                sample.conversation("thread", replies: [answer]),
                sample.conversation("resolved", resolved: true),
            ])
            return VStack(alignment: .leading, spacing: 0) {
                ForEach(PullRow.aligned(patch, split: false)) { row in
                    PullCodeRow(reader: reader, row: row)
                }
            }
            .background(Color(uiColor: .systemBackground))
            .reviewRoot()
        }
    }

    #Preview("GitHub threads and private reply") { InlineCommentsExample.view() }
#endif
