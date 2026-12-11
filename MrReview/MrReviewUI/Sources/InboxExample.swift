#if DEBUG
    import MrReviewAPI
    import MrReviewCore
    import SwiftUI

    struct InboxExample: View {
        var interrupted = false
        var showDetails = false

        static var discussion: [InboxRow] {
            let registration = UUID()
            let id = PullID(repository: "example/Books", number: 64)
            let title = "Keep one copy of each book"
            let source = "example/Books #64"
            let questions = [
                "Downloads.swift:42 · What happens if the connection drops here?",
                "Receipt.swift:18 · Can we reuse the saved receipt?",
                "BooksTests.swift:87 · Please cover a second retry.",
            ]
            let threads = questions.enumerated().map { index, detail in
                InboxRow(
                    id: "thread-\(index)",
                    version: "1",
                    section: .owner,
                    source: source,
                    title: title,
                    reason: "Decision open on a GitHub thread · " + detail,
                    target: .code(.init(
                        id: id,
                        registration: registration,
                        threadID: "thread-\(index)",
                    )),
                )
            }
            return threads + [.init(
                id: "ready",
                version: "1",
                section: .ready,
                source: source,
                title: title,
                reason: "Files remaining",
                remaining: 2,
                target: .pull(
                    id,
                    registration: registration,
                ),
            )]
        }

        static func rows(newPull: Int? = nil) -> [InboxRow] {
            let registration = UUID()
            func pull(
                _ number: Int,
                _ title: String,
                _ position: Int,
                _ remaining: Int,
            ) -> InboxRow {
                .init(
                    id: String(number),
                    version: "1",
                    section: .ready,
                    source: "Guides #\(number)",
                    title: title,
                    reason: position == 4 ? "Changed since review" : "New pull request",
                    remaining: remaining,
                    stackID: "downloads",
                    stackPosition: position,
                    target: .pull(
                        .init(repository: "example/Guides", number: number),
                        registration: registration,
                    ),
                    newReviewCreatedAt: number == newPull ?
                        Date(timeIntervalSince1970: 1_796_817_600) : nil,
                )
            }
            return [
                .init(
                    id: "reply",
                    version: "1",
                    section: .owner,
                    source: "Plan · Downloads",
                    title: "Resume interrupted transfers",
                    reason: "The agent replied. Decide whether to retry after a saved receipt.",
                    target: .plan("downloads"),
                ),
                .init(
                    id: "batch",
                    version: "1",
                    section: .owner,
                    source: "Plan · Reading list",
                    title: "Keep articles offline",
                    reason: "Three edits are ready for a batch request.",
                    target: .batch("offline"),
                ),
                pull(32, "Recover queued downloads", 4, 1),
                pull(
                    33,
                    "Retry interrupted requests",
                    5,
                    4,
                ),
                .init(
                    id: "asking",
                    version: "1",
                    section: .agent,
                    source: "Private question · Guides #29",
                    title: "Handle timeouts",
                    reason: "Waiting for the agent to check cancellation.",
                    target: .plan("example"),
                ),
            ]
        }

        var body: some View {
            let reasons = Self.discussion
            let rows = reasons + Self.rows(newPull: 33)
            let status = InboxStatus(
                connection: interrupted ? .interrupted(URLError(.notConnectedToInternet)) :
                    .current,
                showingSaved: interrupted,
                page: InboxPage(
                    revision: "saved",
                    next: nil,
                    rows: rows,
                    refreshed: Date(timeIntervalSince1970: 1_796_817_600),
                    issues: [],
                    emptySelection: false,
                    refreshing: true,
                ),
                problems: [],
            )
            NavigationStack {
                List {
                    InboxRows(
                        sections: InboxGroup.sections(rows, query: ""),
                        open: { _, _ in },
                        remind: { _ in },
                        cancel: { _ in },
                        expanded: showDetails ? Set(reasons.map(InboxEntry.ID.init)) : [],
                    )
                }
                .listStyle(.sidebar)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    InboxFooter(status: status, retry: {})
                }
                .navigationTitle("Inbox")
            }.environment(\.timeZone, .gmt).reviewRoot()
        }
    }
#endif
