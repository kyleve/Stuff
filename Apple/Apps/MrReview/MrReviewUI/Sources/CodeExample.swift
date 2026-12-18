#if DEBUG
    import Foundation
    import MrReviewAPI
    import MrReviewCore
    import SwiftUI

    @MainActor
    struct CodeExample {
        let review: PullReview = {
            let original = PullRuleExample().review
            let base = "ffd27cda", head = "981cee71"
            let summary = PullSummary(
                id: original.metadata.summary.id,
                title: "Update AccessibilitySnapshot",
                baseRef: "main",
                headRef: "upgrade",
                base: base,
                head: head,
                draft: false,
                state: "OPEN",
            )
            return PullReview(
                repository: original.repository,
                metadata: .init(summary: summary, body: nil, stack: [], issue: nil),
                diff: .init(
                    id: original.diff.id,
                    base: base,
                    mergeBase: base,
                    head: head,
                    files: original.diff.files,
                ),
                focus: [],
                plans: [],
            )
        }()

        var scope: CodeScope {
            .init(
                repository: review.repository,
                viewerID: "owner",
                id: review.metadata.summary.id,
                pullNodeID: "node",
                baseRef: "main",
                base: review.diff.base,
                head: review.diff.head,
                state: "OPEN",
                changedFiles: 1,
            )
        }

        var anchor: CodeAnchor {
            .init(
                target: .init(
                    id: scope.id,
                    registration: review.repository.registration,
                    comparison: review.diff.id,
                    fileID: "lock",
                ),
                commit: review.diff.head,
                path: "Package.resolved",
                side: .new,
                lines: 10 ... 10,
                quote: #""version" : "0.13.1""#,
            )
        }

        var thread: CodeThread {
            conversation("thread")
        }

        func conversation(
            _ id: String,
            side: PullSide? = .new,
            lines: ClosedRange<Int>? = 10 ... 10,
            resolved: Bool = false,
            outdated: Bool = false,
            replies: [CodeMessage] = [],
            quote: String? = nil,
        ) -> CodeThread {
            .init(
                id: id,
                path: anchor.path,
                side: side,
                startSide: nil,
                lines: lines,
                originalLines: lines,
                originalCommit: review.diff.head,
                quote: quote ?? anchor.quote,
                resolved: resolved,
                outdated: outdated,
                canReply: true,
                canResolve: !resolved,
                canReopen: resolved,
                messages: [
                    .init(
                        id: "first",
                        author: "Alex",
                        mine: false,
                        body: "Will this affect existing snapshots?",
                        url: scope.id.url,
                        updated: "Yesterday",
                        reviewID: nil,
                        replyTo: nil,
                        state: nil,
                    ),
                ] + replies,
            )
        }

        var editedReply: String {
            draft.body + " Please include Dark Mode."
        }

        var draft: CodeDraft {
            .init(
                id: UUID(),
                version: UUID(),
                parent: nil,
                anchor: anchor,
                threadID: thread.id,
                body: "Could we check a large-text snapshot before merging?",
                includesAgentText: false,
            )
        }

        func state(
            _ drafts: [CodeDraft],
            threads: [CodeThread]? = nil,
            pending: Bool = false,
            reviews: [CodeReview] = [],

            unsynced: Set<UUID> = [],
        ) -> CodeWorkspace {
            let summary = CodeMessage(
                id: "other",
                author: "owner",
                mine: true,
                body: "Pending summary",
                url: scope.id.url,
                updated: "Today",
                reviewID: "pending",
                replyTo: nil,
                state: "PENDING",
            )
            let feedback = CodeFeedback(
                scope: scope,
                threads: threads ?? [thread],
                reviews: pending ? [.init(
                    summary: summary,
                    commit: review.diff.head,
                    messages: [],
                )] : reviews,
                conversation: [],
                refreshed: Date(timeIntervalSince1970: 0),
            )
            return .init(
                drafts: drafts,
                origins: [],
                questions: [],
                feedback: feedback,
                issue: nil,
                submissions: [],
                actions: [],
                unsynced: unsynced,
            )
        }

        var discussionExample: CodeWorkspace {
            let media = "https://media.githubusercontent.com/media/sample/Stuff/981cee71"
            let answer = CodeMessage(
                id: "reply",
                author: "Sam",
                mine: false,
                body: """
                The snapshots still match in <strong>both appearances</strong>.

                [<img alt="Light mode" src="\(media)/light.png">](\(media)/light.png) [<img alt="Dark mode" src="\(media)/dark.png">](\(media)/dark.png)
                """,
                url: scope.id.url,
                updated: "Today",
                reviewID: "review",
                replyTo: "first",
                state: nil,
            )
            let approval = CodeMessage(
                id: "review",
                author: "Sam",
                mine: false,
                body: "The dependency update looks good.",
                url: scope.id.url,
                updated: "Today",
                reviewID: "review",
                replyTo: nil,
                state: "APPROVED",
            )
            return state([draft], threads: [
                conversation(thread.id, replies: [answer]),
                conversation("done", lines: 8 ... 8, resolved: true),
            ], reviews: [.init(summary: approval, commit: review.diff.head, messages: [answer])])
        }

        var service: CodeService {
            .init(
                load: { .current(state([])) },
                change: { _ in state([]) },
                preview: { _ in throw CancellationError() },
            )
        }

        func preview(_ drafts: [CodeDraft]) -> CodePreview {
            .init(
                scope: scope,
                comparison: review.diff.id,
                mergeBase: review.diff.mergeBase,
                drafts: drafts,
                replies: [thread],
            )
        }

        func sample() -> some View {
            let reader = PullReader(review, discussion: service)
            let code = reader.code!
            let value = draft
            code.state = state([value])
            code.selected = [value.version]
            code.open(.preview(UUID(), preview([value])))
            return CodeDiscussionView(reader: reader, code: code).reviewRoot()
        }
    }
#endif
