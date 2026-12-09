#if DEBUG
    import MrReviewAPI
    import MrReviewCore
    import SwiftUI

    struct InboxExample: View {
        var interrupted = false

        static var rows: [InboxRow] {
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
            NavigationStack {
                List {
                    let rows = Self.rows
                    if interrupted {
                        InboxSummary(
                            status: InboxStatus(
                                connection: .interrupted(URLError(.notConnectedToInternet)),
                                showingSaved: true,
                                problem: false,
                            ),
                            problem: nil,
                            page: InboxPage(
                                revision: "saved",
                                next: nil,
                                rows: rows,
                                refreshed: Date(timeIntervalSince1970: 1_796_817_600),
                                issues: [],
                                emptySelection: false,
                            ),
                            rows: rows,
                            query: "",
                            retry: {},
                            all: {},
                        )
                    }
                    InboxRows(
                        rows: rows,
                        query: "",
                        open: { _ in },
                        remind: { _ in },
                        cancel: { _ in },
                    )
                }
                .navigationTitle("Inbox")
            }.environment(\.timeZone, .gmt).reviewRoot()
        }
    }
#endif
