#if DEBUG
    import Foundation
    import MrReviewAPI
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
            .init(
                id: "thread",
                path: anchor.path,
                side: anchor.side,
                startSide: nil,
                lines: anchor.lines,
                originalLines: anchor.lines,
                originalCommit: review.diff.head,
                quote: anchor.quote,
                resolved: false,
                outdated: false,
                canReply: true,
                canResolve: true,
                canReopen: false,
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
                ],
            )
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
            pending: Bool = false,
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
                threads: [thread],
                reviews: pending ? [.init(
                    summary: summary,
                    commit: review.diff.head,
                    messages: [],
                )] : [],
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

        var service: CodeService {
            .init(
                load: { state([]) },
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
            let code = CodeReader(review, service: service)
            let value = draft
            code.state = state([value])
            code.selected = [value.version]
            return NavigationStack {
                CodeSubmissionView(code: code, id: UUID(), preview: preview([value]))
            }.reviewRoot()
        }
    }
#endif
