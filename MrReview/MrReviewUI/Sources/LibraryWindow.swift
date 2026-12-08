import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

enum LibrarySelection: Hashable {
    case plan(String)
    case pull(PullID)
}

enum ReviewPush: Hashable {
    case plan(ReviewDestination)
    case pull(PullID)
}

@MainActor @Observable
final class ReviewNavigation {
    struct Request: Equatable {
        let target: ReviewDestination
        let nonce = UUID()
    }

    var selection: LibrarySelection? {
        didSet {
            if oldValue != selection {
                resumeOnOpen = nil
                request = nil
                pinned = nil
                path = []
            }
        }
    }

    var path: [ReviewPush] = []
    var column = NavigationSplitViewColumn.sidebar
    var request: Request?
    var pinned: PullDestination?
    var resumeOnOpen: UUID?
    var opening = UUID()
    var message: String?
    var pasting = false
    var settings = false

    func open(_ url: URL) {
        if let target = ReviewDestination(url: url) {
            selection = .plan(target.reviewID)
            request = Request(target: target)
        } else if let target = PullDestination(url: url) {
            selection = .pull(target.id)
            pinned = target
        } else if let id = PullID(url: url) {
            selection = .pull(id)
            pinned = nil
        } else {
            message = "Check the plan, pull request, version or discussion link."
            return
        }
        resumeOnOpen = nil
        opening = UUID()
        path = []
        column = .detail
        pasting = false
        settings = false
    }
}

struct LibraryWindow: View {
    let session: ReviewSession
    @Bindable var navigation: ReviewNavigation
    let inspect: (() -> Void)?
    let forget: () async throws -> Void
    @State private var query = ""
    @State private var listings: [PullListing] = []
    @State private var pullFailure: String?
    @State private var refreshed: Date?
    private var authorized: [PullListing] {
        listings.filter { session.pullRegistrations?.contains($0.repository.registration) == true }
    }

    private var reviews: [ReviewSummary] {
        session.reviews
            .filter {
                query.isEmpty || "\($0.title) \($0.series)".localizedCaseInsensitiveContains(query)
            }
    }

    var body: some View {
        Group {
            if session.paired {
                library
            } else {
                PairView(
                    connection: session.connection,
                    changingPairing: session.changingPairing,
                    inspect: inspect,
                    pendingLink: navigation.selection != nil,
                    pair: session.pair(server:request:),
                )
            }
        }
        .alert(
            "Review link",
            isPresented: Binding(
                get: { navigation.message != nil },
                set: {
                    if !$0 {
                        navigation.message = nil
                    }
                },
            ),
        ) {
            Button("OK") {}
        } message: { Text(navigation.message ?? "") }
        .sheet(isPresented: $navigation.pasting) { PasteReviewLink(navigation: navigation) }
        .sheet(isPresented: $navigation.settings) {
            ConnectionSettings(session: session, inspect: inspect, forget: forget)
        }
    }

    private var library: some View {
        NavigationSplitView(preferredCompactColumn: $navigation.column) {
            List(selection: $navigation.selection) {
                ConnectionStatus(session: session)
                if let pullFailure {
                    Text(pullFailure).font(.caption)
                }
                if let refreshed, !authorized.isEmpty {
                    Text("Last pull request check \(refreshed.formatted())").font(.caption)
                }
                ForEach(authorized, id: \.repository.registration) { listing in
                    PullSection(listing: listing, query: query)
                }
                Section("Plans") {
                    ForEach(reviews) { review in
                        NavigationLink(value: LibrarySelection.plan(review.id)) {
                            VStack(alignment: .leading) {
                                Text(review.title).font(.headline)
                                Text(review.series).font(.caption).foregroundStyle(.secondary)
                                if let issue = review.issue {
                                    Label(issue, systemSymbol: .exclamationmarkTriangle)
                                        .font(.caption)
                                }
                                if let issue = review.historyIssue {
                                    Label(issue, systemSymbol: .exclamationmarkTriangle)
                                        .font(.caption)
                                }
                            }
                        }
                    }
                    if reviews.isEmpty, session.checked != nil {
                        Text(query
                            .isEmpty ? "No plans found." : "No matching plans.")
                    }
                }
            }
            .navigationTitle("Reviews")
            .searchable(text: $query, prompt: "Find a plan or pull request")
            .refreshable { await session.refresh() }
            .toolbar {
                Button("Open Review Link", systemSymbol: .link) { navigation.pasting = true }
                    .keyboardShortcut("o")
                Button("Refresh", systemSymbol: .arrowClockwise) { Task { await session.refresh() }
                }
                .keyboardShortcut("r")
                Button("Connection", systemSymbol: .gearshape) { navigation.settings = true }
            }
        } detail: {
            NavigationStack(path: $navigation.path) {
                selected
                    .navigationDestination(for: ReviewPush.self) { next in
                        switch next {
                            case let .pull(id): pull(id, pinned: nil)
                            case let .plan(destination): LinkedPlan(
                                    session: session,
                                    destination: destination,
                                )
                        }
                    }
            }
        }
        .task(id: session.pullRefresh) {
            guard session.pullRegistrations != nil else { return }
            listings = authorized
            do {
                let result = try await session.pullListings()
                guard !Task.isCancelled else { return }
                listings = result
                refreshed = Date()
                pullFailure = nil
            } catch {
                if !Task
                    .isCancelled
                {
                    pullFailure = "Couldn’t refresh pull requests. " + explanation(error)
                }
            }
        }
    }

    private func pull(_ id: PullID, pinned: PullDestination?, resume: UUID? = nil) -> some View {
        PullDetail(
            session: session,
            id: id,
            pinned: pinned,
            latest: authorized.flatMap(\.pulls).first { $0.id == id },
            resumeOnOpen: resume,
        )
    }

    @ViewBuilder private var selected: some View {
        switch navigation.selection {
            case let .pull(id):
                pull(id, pinned: navigation.pinned, resume: navigation.resumeOnOpen)
                    .id(navigation.opening).id(id)
            case let .plan(id):
                if let review = session.reviews.first(where: { $0.id == id }) {
                    AvailablePlan(session: session, summary: review, navigation: navigation).id(id)
                } else if case .checking = session.connection {
                    ProgressView("Finding your plan")
                } else {
                    ContentUnavailableView(
                        "Plan unavailable",
                        systemSymbol: .document,
                        description: Text("Refresh the library or check the checkout on your Mac."),
                    )
                }
            case nil:
                ContentUnavailableView("Choose a review", systemSymbol: .document)
        }
    }
}

private struct PullSection: View {
    let listing: PullListing
    let query: String
    var body: some View {
        Section(listing.repository.name) {
            if let issue = listing.issue {
                Text(issue).font(.caption)
            }
            ForEach(listing.pulls.filter(matches)) { pull in
                NavigationLink(value: LibrarySelection.pull(pull.id)) {
                    VStack(alignment: .leading) {
                        Text(verbatim: pull.title).font(.headline)
                        Text("#\(pull.id.number) · \(pull.draft ? "Draft" : pull.state)")
                            .font(.caption)
                    }
                }
            }
        }
    }

    private func matches(_ pull: PullSummary) -> Bool {
        query.isEmpty || "\(pull.id.repository) #\(pull.id.number) \(pull.title)"
            .localizedCaseInsensitiveContains(query)
    }
}

private struct LinkedPlan: View {
    let session: ReviewSession
    let destination: ReviewDestination
    @State private var navigation: ReviewNavigation

    init(session: ReviewSession, destination: ReviewDestination) {
        self.session = session
        self.destination = destination
        let navigation = ReviewNavigation()
        navigation.selection = .plan(destination.reviewID)
        navigation.request = .init(target: destination)
        _navigation = State(initialValue: navigation)
    }

    var body: some View {
        if destination.association != nil,
           let summary = session.reviews.first(where: { $0.id == destination.reviewID })
        {
            AvailablePlan(session: session, summary: summary, navigation: navigation)
        } else {
            ContentUnavailableView("Registered plan unavailable", systemSymbol: .document)
        }
    }
}

struct ConnectionStatus: View {
    let session: any DiscussionSession

    var body: some View {
        VStack(alignment: .leading) {
            switch session.connection {
                case .unpaired: EmptyView()
                case .checking: Text("Checking for updates…")
                case .current: Text("Connected")
                case let .interrupted(error):
                    Label(
                        session
                            .checked == nil ? "Waiting for the first sync" : "Showing saved data",
                        systemSymbol: .exclamationmarkTriangle,
                    )
                    Text(explanation(error))
            }
            if let date = session.checked {
                Text("Last synced \(date.formatted(date: .abbreviated, time: .shortened))")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.footnote)
        .accessibilityElement(children: .combine)
    }
}

/// A paused registration stays listed so the outbox and its recovery text
/// survive maintenance. Remove the entire reader, including any open sheets.
private struct AvailablePlan: View {
    let session: ReviewSession
    let summary: ReviewSummary
    let navigation: ReviewNavigation

    var body: some View {
        if summary.paused {
            ContentUnavailableView {
                Label("Plan temporarily unavailable", systemSymbol: .exclamationmarkTriangle)
            } description: {
                Text(summary.issue ?? "The registered checkout is paused for maintenance.")
                Text("To recover drafts, open Connection and expand Saved text.")
            } actions: {
                Button("Refresh") { Task { await session.refresh() } }
            }
        } else if let association = navigation.request?.target.association {
            RegisteredPlan(
                session: session,
                summary: summary,
                navigation: navigation,
                association: association,
            )
            .id(association)
        } else {
            ReviewDetail(session: session, summary: summary, navigation: navigation)
        }
    }
}

extension PullAssociation {
    var reviewLabel: String {
        "Registered plan · \(series) · \(id.repository) #\(id.number)"
    }
}

/// Validate before presenting the plan and again on each library sync. The
/// service checks the same binding on every save, including queued retries.
private struct RegisteredPlan: View {
    let session: ReviewSession
    let summary: ReviewSummary
    let navigation: ReviewNavigation
    let association: PullAssociation
    @State private var verified = false
    @State private var problem: String?

    var body: some View {
        Group {
            if session.pullRegistrations?.contains(association.registration) != true {
                unavailable("Check that the original repository is enabled on the mini.")
            } else if let problem {
                unavailable(problem)
            } else if verified {
                ReviewDetail(session: session, summary: summary, navigation: navigation)
            } else {
                ProgressView("Checking the registered plan")
            }
        }
        .task(id: session.pullRefresh) {
            do {
                try await session.validate(association, reviewID: summary.id)
                guard !Task.isCancelled else { return }
                verified = true
                problem = nil
            } catch {
                guard !Task.isCancelled else { return }
                verified = false
                problem = explanation(error)
            }
        }
    }

    private func unavailable(_ reason: String) -> some View {
        ContentUnavailableView {
            Label("Registered plan unavailable", systemSymbol: .exclamationmarkTriangle)
        } description: {
            Text(reason)
            Text(
                "Open Connection to recover saved text. Choose a new destination before sending it elsewhere.",
            )
        } actions: {
            Button("Refresh") { Task { await session.refresh() } }
            Link("Open on GitHub", destination: association.id.url)
        }
    }
}
