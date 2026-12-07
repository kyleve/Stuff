#if DEBUG
    import MrReviewAPI
    import MrReviewCore
    import SwiftUI

    @MainActor
    final class DiscussionFixture: DiscussionSession {
        let reviews = [ReviewSummary(
            id: "review",
            title: "Retry policy",
            series: "recovery",
            digest: "6ab8e7cf9132",
            canWrite: true,
        )]
        var connection: ReviewSession.Connection {
            .current
        }

        var checked: Date? {
            nil
        }

        let content: ReviewContent
        let page: ReviewDocument
        let value: ReviewDiscussion

        init() {
            let source = "Keep the **last saved copy** until the Mac confirms the replacement."
            let block = ReviewBlock(
                id: "save",
                kind: .paragraph,
                source: source,
                line: 3,
                endLine: 3,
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
                    block,
                ],
            )
            self.page = page
            content = ReviewContent(digest: "6ab8e7cf9132", pages: [page], focus: [], assets: [])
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
                context: nil,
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

        func discussion(_: String, revision _: String?) async throws -> ReviewDiscussion {
            value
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

        func refresh() async {}
        func saveDraft(_: ReviewDraft, reviewID _: String) async throws {
            throw ReviewClientError.unavailable
        }

        func discardDraft(_: ReviewDraft, reviewID _: String) async throws {
            throw ReviewClientError.unavailable
        }

        func submit(_: DiscussionMutation, reviewID _: String, draft _: ReviewDraft?) async throws {
            throw ReviewClientError.unavailable
        }

        func discardPending(_: String, reviewID _: String) async throws {
            throw ReviewClientError.unavailable
        }
    }

    struct DiscussionPreview: View {
        let wide: Bool
        @State private var reader = DiscussionFixture().reader()

        var body: some View {
            Group {
                if wide, let display = reader.display {
                    NavigationStack {
                        ReaderView(reader: display.reader) { _ in Data() }
                            .modifier(DiscussionMargin(reader: reader))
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
