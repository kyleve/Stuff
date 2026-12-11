#if DEBUG
    import MrReviewAPI
    import SwiftUI

    extension ReviewBarState {
        static func example(page: Bool, total: Int = 1, folded: Int = 0) -> Self {
            let summary = page ? (total == 1 ? "0 of 1 page reviewed" : "0 of 2 pages reviewed") : "0 of 1 file reviewed"
            return .init(
                path: page ? nil : "Package.resolved",
                summary: summary,
                details: summary,
                scope: scope(page: page, folded: folded),
                decisions: .init(
                    mark: .init(title: "Reviewed", perform: {}),
                    skip: .init(title: "Skip", perform: {}),
                    next: nil,
                    undo: nil,
                ),
                progress: {},
            )
        }
    }

    struct PaperExample: View {
        @State private var reader = DiscussionFixture(fullPage: true).reader()
        @State private var columns = ReviewColumns()
        @State private var navigation: ReviewNavigation

        init() {
            let selected = ReviewNavigation()
            selected.inboxRowID = .reason("reply")
            _navigation = State(initialValue: selected)
        }

        var body: some View {
            ReviewSplit(columns: columns, navigation: navigation) {
                List {
                    let current = InboxRow(
                        id: "reply",
                        version: "1",
                        section: .owner,
                        source: "Plan",
                        title: "Draft recovery",
                        reason: "The agent replied",
                        target: .plan("review"),
                    )
                    InboxRows(
                        sections: InboxGroup.sections(
                            [current] + InboxExample.rows().filter { $0.id != current.id },
                            query: "",
                        ),
                        open: { _, _ in },
                        remind: { _ in },
                        cancel: { _ in },
                    )
                }
                .listStyle(.sidebar)
                .navigationTitle("Inbox")
            } detail: {
                if let display = reader.display {
                    NavigationStack {
                        ReaderView(reader: display.reader) { _ in Data() }
                            .modifier(DiscussionMargin(reader: reader))
                            .environment(\.reviewBar, .example(page: true, total: 2))
                    }
                }
            }
            .reviewRoot()
        }
    }
#endif
