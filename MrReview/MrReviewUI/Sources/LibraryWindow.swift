import Combine
import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI
import UIKit

enum LibrarySelection: Hashable {
    case plan(String)
    case pull(PullID)
}

enum ReviewPush: Hashable {
    case link(ReviewLink, UUID)
    case plan(ReviewDestination)
    case pull(PullID)
}

@MainActor @Observable
final class ReviewNavigation {
    struct Request: Equatable {
        let target: ReviewDestination
        let nonce = UUID()
    }

    let location = WindowLocation()

    var selection: LibrarySelection? {
        didSet {
            if oldValue != selection {
                location.cancel()
                clearInboxRoute()
                resumeOnOpen = nil
                request = nil
                pinned = nil
                path = []
            }
        }
    }

    var path: [ReviewPush] = [] {
        didSet {
            if oldValue != path {
                location.cancel()
            }
        }
    }

    var column = NavigationSplitViewColumn.sidebar
    var request: Request?
    var checkCurrentLink = false
    var pinned: PullDestination?
    var observedAccess: UUID?
    var inboxRowID: InboxRow.ID?
    var fromInbox = false
    var openOutbox = false
    var inboxPlan: InboxTarget?
    var inboxCode: InboxCodeTarget?
    var draftAssociation: PullAssociation?
    var inboxRegistration: UUID?
    var resumeOnOpen: UUID?
    var opening = UUID() {
        didSet {
            if oldValue != opening {
                location.cancel()
            }
        }
    }

    var message: String?
    var pasting = false
    var settings = false

    func open(_ url: URL) {
        guard let link = ReviewLink(url) else {
            message = "Check the plan, pull request, version or discussion link."
            return
        }
        open(link)
    }
}

struct LibraryWindow: View {
    let session: ReviewSession
    @Bindable var navigation: ReviewNavigation
    let inspect: (() -> Void)?
    let forget: () async throws -> Void
    @Environment(\.scenePhase) private var scene
    @State private var sceneID: String?
    @State private var columns = ReviewColumns()
    @State private var home = InboxModel()
    @State private var all = false
    @State private var query = ""
    @State private var pullFailure: String?
    @State private var refreshed: Date?
    private var authorized: [PullListing] {
        session.savedListings
            .filter { session.pullRegistrations?.contains($0.repository.registration) == true }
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
        .onChange(of: session.inboxAccess, initial: true) { _, access in
            let previous = navigation.observedAccess
            navigation.observedAccess = access
            guard let previous, previous != access else { return }
            // Source failures and a pending reminder may identify a removed
            // checkout even when that checkout contributed no visible row.
            home = InboxModel()
            pullFailure = nil
            refreshed = nil
            navigation.retireInbox(
                plans: Set(session.reviews.map(\.id)),
                registrations: session.pullRegistrations ?? [],
            )
        }
        .onChange(of: session.paired) { _, paired in
            if !paired {
                home = InboxModel()
            }
        }
        .background(ReviewSceneID(id: $sceneID).frame(width: 0, height: 0))
        .onChange(of: sceneID) { deliver() }
        .onChange(of: scene) { deliver() }
        .onChange(of: session.inboxTarget) { deliver() }
        .onReceive(NotificationCenter.default
            .publisher(for: UIScene.didDisconnectNotification)) { _ in deliver() }
        .sheet(item: $home.reminder) { row in
            if home.rows(session).contains(row) {
                InboxReminder(
                    row: row,
                    blocked: home.reminderBlocked(row, pending: session.pendingInbox),
                ) { home.save(session, row, due: $0) }
            } else {
                Text("This item changed. Check the inbox before setting a reminder.")
            }
        }
        .sheet(isPresented: $home.alerts) { InboxAlerts(session: session) }
        .sheet(isPresented: $navigation.pasting) { PasteReviewLink(navigation: navigation) }
        .sheet(isPresented: $navigation.settings) {
            ConnectionSettings(session: session, inspect: inspect, forget: forget)
        }
    }

    private func deliver() {
        guard scene == .active, let sceneID, let delivery = session.inboxTarget else { return }
        let windows = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.map {
            ReviewRecipient(
                id: $0.session.persistentIdentifier,
                active: $0.activationState == .foregroundActive,
                key: $0.windows.contains(where: \.isKeyWindow),
            )
        }
        guard ReviewRecipient.choose(delivery.sceneID, among: windows) == sceneID else { return }
        session.inboxTarget = nil
        home.reminder = nil
        home.alerts = false
        navigation.open(delivery.target, session: session)
    }

    private var library: some View {
        ReviewSplit(columns: columns, navigation: navigation) {
            List(selection: $navigation.selection) {
                Picker("Browse", selection: $all) {
                    Text("Home").tag(false)
                    Text("All reviews").tag(true)
                }.pickerStyle(.segmented)
                ConnectionStatus(session: session)
                if !session.recoveredText.isEmpty {
                    Button("Check recovered text in Connection") { navigation.settings = true }
                }
                if !all {
                    HomeInbox(session: session, model: home, query: query, open: { row in
                        let previous = navigation.opening
                        navigation.open(row.target, session: session)
                        if previous != navigation.opening {
                            navigation.inboxRowID = row.id
                        }
                    }, outbox: { id, association in navigation.showOutbox(
                        id,
                        association: association,
                    ) }, all: { query = ""; all = true })
                } else {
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
                                Label {
                                    VStack(alignment: .leading) {
                                        Text(review.title).font(.body.weight(.medium))
                                        Text(review.series).font(.caption)
                                            .foregroundStyle(.secondary)
                                        if let issue = review.issue {
                                            Label(issue, systemSymbol: .exclamationmarkTriangle)
                                                .font(.caption)
                                        }
                                        if let issue = review.historyIssue {
                                            Label(issue, systemSymbol: .exclamationmarkTriangle)
                                                .font(.caption)
                                        }
                                    }
                                } icon: { Image(systemSymbol: .docText) }
                            }
                        }
                        if reviews.isEmpty, session.checked != nil {
                            Text(query
                                .isEmpty ? "No plans found." : "No matching plans.")
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationTitle(all ? "All reviews" : "Inbox")
            .searchable(text: $query, prompt: "Find a plan or pull request")
            .refreshable { await session.refresh() }
            .task(id: [session.pullRefresh, session.inboxAccess, session.localCodeRefresh]) {
                await home.loadLocalDrafts(session)
            }
            .toolbar {
                Button("Inbox notifications", systemSymbol: .bell) { home.alerts = true }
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
                            case let .link(.pull(id, pinned), _): pull(
                                    id,
                                    pinned: pinned,
                                    linked: true,
                                )
                            case let .link(.plan(destination), _): LinkedPlan(
                                    session: session,
                                    destination: destination,
                                )
                            case let .pull(id): pull(id, pinned: nil)
                            case let .plan(destination): LinkedPlan(
                                    session: session,
                                    destination: destination,
                                )
                        }
                    }
            }
        }
        .modifier(ReviewWorkspace(columns: columns))
        .task(id: session.pullRefresh) {
            guard session.pullRegistrations != nil else { return }
            let access = session.inboxAccess
            do {
                _ = try await session.pullListings()
                guard !Task.isCancelled, access == session.inboxAccess else { return }
                refreshed = Date()
                pullFailure = nil
            } catch {
                if !Task.isCancelled, access == session.inboxAccess {
                    pullFailure = "Couldn’t refresh pull requests. " + explanation(error)
                }
            }
        }
    }

    private func pull(
        _ id: PullID,
        pinned: PullDestination?,
        resume: UUID? = nil,
        inbox: Bool = false,
        linked: Bool = false,
    ) -> some View {
        PullDetail(
            session: session,
            id: id,
            pinned: pinned,
            verifyCurrentBeforeReading: pinned == nil &&
                (linked || (inbox && navigation.checkCurrentLink)),
            requiredRegistration: inbox ? navigation.inboxRegistration : nil,
            inboxCode: inbox ? navigation.inboxCode : nil,
            resumeOnOpen: resume,
        )
    }

    @ViewBuilder private var selected: some View {
        switch navigation.selection {
            case let .pull(id):
                pull(id, pinned: navigation.pinned, resume: navigation.resumeOnOpen, inbox: true)
                    .id(navigation.opening).id(id)
            case let .plan(id):
                if let review = session.reviews.first(where: { $0.id == id }) {
                    AvailablePlan(session: session, summary: review, navigation: navigation)
                        .id(navigation.opening).id(id)
                } else if case .checking = session.connection {
                    ProgressView("Finding your plan")
                } else {
                    ContentUnavailableView(
                        "Plan unavailable",
                        systemSymbol: .document,
                        description: Text("Refresh the library or check the checkout on your Mac."),
                    ).onAppear { navigation.location.pending = nil }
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
                    Label {
                        VStack(alignment: .leading) {
                            Text(verbatim: pull.title).font(.body.weight(.medium))
                            Text("#\(pull.id.number) · \(pull.draft ? "Draft" : pull.state)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    } icon: { Image(systemSymbol: .arrowTriangleBranch) }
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
        if let summary = session.reviews.first(where: { $0.id == destination.reviewID }) {
            AvailablePlan(session: session, summary: summary, navigation: navigation)
        } else {
            ContentUnavailableView(
                "Plan unavailable",
                systemSymbol: .document,
                description: Text("Refresh the library or check the checkout on your Mac."),
            )
        }
    }
}

struct ConnectionStatus: View {
    let session: any DiscussionSession
    var showUpdate = true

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
                    if case .differentBuild = error as? ReviewClientError {
                        if showUpdate {
                            ReviewUpdateButton()
                        }
                        Button("Retry") { Task { await session.refresh() } }
                    }
            }
            if let date = session.checked {
                Text("Last synced \(date.formatted(date: .abbreviated, time: .shortened))")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.footnote)
        .buttonStyle(.borderless)
        .accessibilityElement(children: .contain)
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
            }.onAppear { navigation.location.pending = nil }
        } else if let association = navigation.association {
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
    @Environment(\.windowLocation) private var location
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
        }.onAppear { location?.pending = nil }
    }
}

struct ReviewRecipient {
    let id: String
    let active: Bool
    let key: Bool

    static func choose(_ preferred: String?, among windows: [Self]) -> String? {
        // A targeted scene can still be activating after a cold launch.
        // Leave its tap pending even if another reader is already active.
        if let preferred, let target = windows.first(where: { $0.id == preferred }) {
            return target.active ? preferred : nil
        }
        let active = windows.filter(\.active)
        return active.filter(\.key).map(\.id).min() ?? active.map(\.id).min()
    }
}

struct ReviewSceneID: UIViewRepresentable {
    @Binding var id: String?

    final class Probe: UIView {
        var report: ((String?) -> Void)?
        override func didMoveToWindow() {
            super.didMoveToWindow()
            Task { @MainActor [weak self] in
                self?.report?(self?.window?.windowScene?.session.persistentIdentifier)
            }
        }
    }

    func makeUIView(context _: Context) -> Probe {
        Probe()
    }

    func updateUIView(_ view: Probe, context _: Context) {
        view.report = { id = $0 }
    }
}
