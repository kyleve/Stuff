#if DEBUG
    import MrReviewAPI
    import MrReviewCore
    import SwiftUI

    @MainActor
    final class DiscussionFixture: DiscussionSession {
        func copied(_: InboxCopy) async throws {}
        let reviews = [ReviewSummary(
            id: "review",
            title: "Retry policy",
            series: "recovery",
            digest: "6ab8e7cf9132",
            discussionDigest: "",
            guidanceDigest: "",
            seriesIdentity: "mac-mini-recovery",
        )]
        var connection: ReviewSession.Connection = .current(.init())

        var checked: Date? {
            nil
        }

        let content: ReviewContent
        let page: ReviewDocument
        let value: ReviewDiscussion

        init(fullPage: Bool = false) {
            let source = "Keep the **last saved copy** until the Mac confirms the replacement."
            let block = ReviewBlock(
                id: "save",
                kind: .paragraph,
                source: source,
                line: fullPage ? 7 : 3,
                endLine: fullPage ? 7 : 3,
            )
            let page = ReviewDocument(
                id: "page",
                path: "01-recovery.md",
                title: "Retry policy",
                blocks: [
                    ReviewBlock(
                        id: "title",
                        kind: .heading,
                        source: "# Retry policy",
                        line: 1,
                        endLine: 1,
                        level: 1,
                        text: "Retry policy",
                    ),
                ] + (fullPage ? [
                    .init(
                        id: "intro",
                        kind: .paragraph,
                        source: "A reviewer writes a comment on the train. The Mac saves it, but the phone loses its connection before it gets a receipt. When the phone reconnects, it needs to know whether to send the comment again.",
                        line: 3,
                        endLine: 3,
                    ),
                    .init(
                        id: "keep",
                        kind: .heading,
                        source: "## Keep a local copy",
                        line: 5,
                        endLine: 5,
                        level: 2,
                        text: "Keep a local copy",
                    ),
                    block,
                    .init(
                        id: "retry",
                        kind: .heading,
                        source: "## Retry the same version",
                        line: 9,
                        endLine: 9,
                        level: 2,
                        text: "Retry the same version",
                    ),
                    .init(
                        id: "receipt",
                        kind: .paragraph,
                        source: "Each saved version has an identifier. If the Mac has already seen that identifier, it returns the original receipt. The thread still contains one comment, even after several retries.",
                        line: 11,
                        endLine: 11,
                    ),
                ] : [block]),
            )
            self.page = page
            let checks = ReviewDocument(
                id: "checks",
                path: "02-checks.md",
                title: "Device checks",
                blocks: [],
            )
            content = ReviewContent(
                digest: "6ab8e7cf9132",
                pages: fullPage ? [page, checks] : [page],
                focus: [],
                assets: [],
            )
            let anchor = DiscussionAnchor(
                page: page.path,
                blockID: block.id,
                digest: "6ab8e7cf9132",
                quote: "last saved copy",
                spans: [.init(start: 11, end: 26)],
            )
            let context = DiscussionContext(anchor: anchor, excerpt: source, blockDigest: "saved")
            let question = DiscussionEvent(
                id: "question",
                actor: .owner("Reviewer"),
                timestamp: "Dec 6, 10:30",
                action: .post(
                    anchor: anchor,
                    body: "What if the Mac saves the comment but the receipt gets lost?",
                    handler: .batch,
                    draftID: "draft",
                    versionID: "edit",
                ),
                viewed: anchor.version,
                context: context,
            )
            let reply = DiscussionEvent(
                id: "answer",
                actor: .agent("Planning"),
                timestamp: "Dec 6, 10:35",
                action: .reply(
                    threadID: "thread",
                    requestID: "question",
                    assignmentID: "assignment",
                    openingID: "question",
                    body: "Retry the same version. The Mac returns the original receipt.",
                ),
                viewed: DiscussionVersion(digest: "93d4ac32b115"),
            )
            value = ReviewDiscussion(threads: [
                ReviewThread(
                    id: "thread",
                    events: [question, reply],
                    anchor: anchor,
                    placement: anchor,
                    openingID: "question",
                ),
            ])
        }

        func reader() -> DiscussionReader {
            let model = ReviewDetailModel()
            model.displayed = DisplayedReview(
                reader: ReaderState(content: content, page: page),
                revision: nil,
            )
            let reader = DiscussionReader(session: self, reviewID: "review", model: model)
            reader.discussion = value
            reader.index = DiscussionIndex(value, digest: content.digest)
            reader.open(.thread("thread"), reveal: false)
            return reader
        }

        var load: (() async throws -> ReviewDiscussion)?
        var savedDrafts: [ReviewDraft] = []
        var submissions: [DiscussionMutation] = []
        var retries: [String] = []
        var returned: [String] = []

        func discussion(_: String, revision _: String?) async throws -> ReviewDiscussion {
            if let load {
                return try await load()
            }
            return value
        }

        func evidence(
            _: String,
            digest _: String,
        ) async throws -> Data {
            throw ReviewClientError.unavailable
        }

        func outbox(_: String) -> ReviewOutbox {
            ReviewOutbox()
        }

        var available = true
        var agent: ReviewAgent? = ReviewAgent(id: "linked", forksConversation: true)
        var immediateRetries: [ImmediateRetry] = []
        var loseRetryResponse = false

        func answers(_: String) async throws -> ImmediateAnswers {
            ImmediateAnswers(available: available, jobs: [], agent: agent)
        }

        func retry(_ retry: ImmediateRetry, reviewID: String) async throws -> ImmediateAnswers {
            immediateRetries.append(retry)
            if loseRetryResponse {
                throw URLError(.networkConnectionLost)
            }
            return try await answers(reviewID)
        }

        var loadClearance: (() async throws -> ReviewClearance)?
        func clearance(_: String) async throws -> ReviewClearance {
            try await loadClearance?() ?? report
        }

        var report: ReviewClearance {
            let result = ClearanceResult(
                status: "blocked",
                blockers: ["Resolve the open discussion."],
            )
            return ReviewClearance(
                checkedAt: "Dec 6, 10:40",
                scope: "Retry policy",
                signOff: result,
                completion: result,
                publication: "Publication unverified",
                evidence: [],
            )
        }

        func clearancePreview() -> some View {
            let reader = reader()
            reader.browse(.clearance)
            reader.activity.check = .verified(reader.activityKey, report)
            return DiscussionPanel(reader: reader).reviewRoot()
        }

        func batchPreview() -> some View {
            let reader = reader()
            let inputs = BatchInputs(summary: reviews[0], discussion: value)
            let batch = ReviewBatch(
                id: "recovery",
                fingerprint: "example",
                requestIDs: [],
                latestEvents: inputs.latest,
                issues: [],
                branch: "retry-policy",
                files: ["01-recovery.md", "review/threads/question.md"],
                removedInputs: ["illustrations/old-retry-flow.svg": "previous-digest"],
                registration: inputs.registration,
                draftDigest: inputs.draft,
                historyDigest: inputs.history,
                discussionDigest: inputs.discussionDigest,
                guidanceDigest: inputs.guidanceDigest,
            )
            return BatchConfirmation(
                reader: reader,
                preview: BatchPreview(inputs: inputs, selected: [], batch: batch),
            ).reviewRoot()
        }

        func previewBatch(_: String, requestIDs _: [String]) async throws -> ReviewBatch {
            throw ReviewClientError.unavailable
        }

        func refresh() async {}
        func saveDraft(_ draft: ReviewDraft, reviewID _: String) async throws {
            savedDrafts.append(draft)
        }

        func discardDraft(_: ReviewDraft, reviewID _: String) async throws {
            throw ReviewClientError.unavailable
        }

        func submit(
            _ mutation: DiscussionMutation,
            reviewID _: String,
            draft _: ReviewDraft?,
        ) async throws {
            submissions.append(mutation)
        }

        func retryPending(_ id: String, reviewID _: String) async throws {
            retries.append(id)
        }

        func discardPending(_ id: String, reviewID _: String) async throws {
            returned.append(id)
        }
    }

    struct DiscussionPreview: View {
        let wide: Bool
        @State private var reader = DiscussionFixture().reader()
        @State private var navigation: ReviewNavigation

        init(wide: Bool) {
            self.wide = wide
            let navigation = ReviewNavigation()
            navigation.showListedPlan("review")
            _navigation = State(initialValue: navigation)
        }

        var body: some View {
            Group {
                if wide, let display = reader.display {
                    ReviewSplit(navigation: navigation) {
                        List { Text("Draft recovery") }.navigationTitle("Inbox")
                    } detail: {
                        NavigationStack {
                            ReaderView(reader: display.reader) { _ in Data() }
                                .modifier(DiscussionMargin(reader: reader))
                        }
                    }
                } else {
                    DiscussionPanel(reader: reader)
                }
            }
            .reviewRoot()
        }
    }

    #Preview("Conversation") { DiscussionPreview(wide: false) }
#endif
