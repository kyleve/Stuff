#if DEBUG
    import MrReviewAPI
    import SwiftUI

    extension ReviewBarState {
        static func example(
            page: Bool,
            total: Int = 1,
            folded: Int = 0,
            path: String? = nil,
        ) -> Self {
            let unit = page ? "page" : "file"
            let summary = "0 of \(total) \(unit)\(total == 1 ? "" : "s") reviewed"
            return .init(
                path: path,
                summary: summary,
                details: summary,
                scope: folded == 0 ? nil : scope(page: page, folded: folded),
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
        @State private var navigation: ReviewNavigation

        init() {
            let selected = ReviewNavigation()
            selected.selection = .plan("review")
            selected.visit(.review)
            selected.inboxRowID = .reason("reply")
            _navigation = State(initialValue: selected)
        }

        var body: some View {
            ReviewSplit(navigation: navigation) {
                let current = InboxRow(
                    id: "reply",
                    version: "1",
                    section: .owner,
                    source: "Plan",
                    title: "Draft recovery",
                    reason: "The agent replied",
                    target: .plan("review"),
                )
                InboxExample(current: current)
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
