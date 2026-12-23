#if DEBUG
    import MrReviewAPI
    import MrReviewCore
    import SwiftUI

    struct InboxExample: View {
        var current: InboxRow?
        var interrupted = false
        var refreshing = false
        var showDetails = false
        @Environment(\.libraryNavigation) private var navigation
        @State var tab = LibraryTab.home
        @State private var selection: LibrarySelection?
        @State private var query = ""

        static let plans: [ReviewSummary] = [
            .init(
                id: "downloads",
                title: "Resume interrupted transfers",
                series: "Downloads",
                digest: "1",
                details: PlanListDetails(
                    pages: 3,
                    revisions: 2,
                    openThreads: 1,
                    focusCount: 1,
                    focus: ["What happens when the same receipt arrives twice?"],
                ),
            ),
            .init(
                id: "offline",
                title: "Keep articles offline",
                series: "Reading list",
                digest: "1",
            ),
        ]

        static let registration = UUID()
        static let bookRegistration = UUID()
        static let listings: [PullListing] = {
            let guide = PullRepository(
                id: "g",
                name: "example/Guides",
                account: "example",
                registration: registration,
            )
            let book = PullRepository(
                id: "b",
                name: "example/Books",
                account: "example",
                registration: bookRegistration,
            )
            func summary(_ repo: PullRepository, _ number: Int, _ title: String) -> PullSummary {
                PullSummary(
                    id: PullID(repository: repo.name, number: number),
                    title: title,
                    baseRef: "main",
                    headRef: "review",
                    base: "base",
                    head: "head",
                    draft: number == 32,
                    state: "OPEN",
                )
            }
            func count(
                _ name: String,
                _ files: Int,
                _ adds: Int,
                _ deletes: Int,
            ) -> PullChangeCount {
                .init(category: name, files: files, additions: adds, deletions: deletes, binary: 0)
            }
            return [
                PullListing(repository: guide, pulls: [
                    summary(guide, 33, "fix(Network): Retry interrupted requests"),
                    summary(guide, 32, "fix(Queue): Recover queued downloads"),
                ], issue: nil, details: [
                    33: PullListDetails(
                        changes: PullChangeCounts(categories: [
                            count("App code", 2, 84, 12),
                            count("Tests", 2, 130, 4),
                        ], total: count("Total", 4, 214, 16)),
                        stack: [32, 33],
                        focus: [
                            "Does the second request reuse the first receipt?",
                            "Can a late reply clear a newer request?",
                        ],
                    ),
                    32: PullListDetails(changes: PullChangeCounts(categories: [
                        count("App code", 1, 23, 7),
                    ], total: count("Total", 1, 23, 7)), stack: [32, 33]),
                ]),
                PullListing(
                    repository: book,
                    pulls: [summary(book, 64, "feat(Library): Keep one copy of each book")],
                    issue: nil,
                    details: [64: PullListDetails(changes: PullChangeCounts(categories: [
                        count("App code", 2, 146, 38),
                    ], total: count("Total", 2, 146, 38)))],
                ),
            ]
        }()

        static var index: ReviewListIndex {
            ReviewListIndex(listings: listings, plans: plans)
        }

        static var mixedChanges: ReviewListIndex {
            let guide = listings[0]
            let counts = PullChangeCounts(
                categories: [
                    .init(
                        category: "App code",
                        files: 19,
                        additions: 666,
                        deletions: 66,
                        binary: 0,
                    ),
                    .init(category: "Tests", files: 9, additions: 390, deletions: 7, binary: 0),
                    .init(category: "Resources", files: 1, additions: 374, deletions: 0, binary: 0),
                    .init(category: "Markdown", files: 2, additions: 13, deletions: 3, binary: 0),
                    .init(
                        category: "Snapshots changed",
                        files: 14,
                        additions: 0,
                        deletions: 0,
                        binary: 14,
                    ),
                    .init(
                        category: "Snapshots added",
                        files: 9,
                        additions: 0,
                        deletions: 0,
                        binary: 9,
                    ),
                ],
                total: .init(
                    category: "Total",
                    files: 54,
                    additions: 1443,
                    deletions: 76,
                    binary: 23,
                ),
            )
            let listing = PullListing(
                repository: guide.repository,
                pulls: guide.pulls,
                issue: nil,
                details: [33: PullListDetails(changes: counts)],
            )
            return ReviewListIndex(listings: [listing], plans: [])
        }

        static func preview(_ page: ReviewPreview.Page) -> ReviewPreview {
            ReviewPreview(
                identity: .pull(PullID(repository: "example/Guides", number: 33), registration),
                page: page,
            )
        }

        static var discussion: [InboxRow] {
            let registration = bookRegistration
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
            if let current {
                let rows = [current] + Self.rows().filter { $0.id != current.id }
                browser(rows: rows)
                    .environment(\.reviewIndex, Self.index)
            } else if navigation != nil {
                browser(rows: Self.discussion + Self.rows(newPull: 33))
                    .environment(\.reviewIndex, Self.index)
            } else {
                NavigationStack { browser(rows: Self.discussion + Self.rows(newPull: 33)) }
                    .environment(\.reviewIndex, Self.index)
                    .environment(\.timeZone, .gmt)
                    .reviewRoot()
            }
        }

        private func browser(rows: [InboxRow]) -> some View {
            let status = InboxStatus(
                connection: interrupted ? .interrupted(URLError(.notConnectedToInternet)) :
                    .current(.init()),
                showingSaved: interrupted,
                page: InboxPage(
                    revision: "saved",
                    next: nil,
                    rows: rows,
                    refreshed: Date(timeIntervalSince1970: 1_796_817_600),
                    issues: [],
                    emptySelection: false,
                    refreshing: refreshing,
                ),
                problems: [],
                offlineNotice: interrupted,
            )
            return LibraryBrowser(tab: $tab, selection: $selection, query: $query) { page in
                if page == .home {
                    InboxRows(
                        sections: InboxGroup.sections(rows, query: query),
                        open: { _, _ in },
                        remind: { _ in },
                        cancel: { _ in },
                        expanded: showDetails ? Set(Self.discussion.map(InboxEntry.ID.init)) : [],
                    )
                } else {
                    ForEach(Self.listings, id: \.repository.registration) { listing in
                        PullSection(listing: listing, query: query, open: { _ in })
                    }
                    SidebarPlans(
                        reviews: Self.plans.filter { $0.matchesLibraryQuery(query) },
                        query: query,
                        checked: true,
                        open: { _ in },
                    )
                }
            }
            .environment(
                \.offlineToast,
                interrupted ? OfflineToast(context: .library, retry: {}) : nil,
            )
            .toolbar {
                LibraryActions(
                    tab: tab,
                    open: {},
                    status: status,
                    access: Self.registration,
                    refresh: {},
                    settings: {},
                )
            }
        }
    }
#endif
