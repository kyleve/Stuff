import Combine
import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI
import UIKit

extension ReviewSummary {
    func matchesLibraryQuery(_ query: String) -> Bool {
        if paused {
            return query.isEmpty || "\(title) \(series)".localizedCaseInsensitiveContains(query)
        }
        return query.isEmpty || ReviewListInfo(self).matches(query)
    }
}

enum LibrarySelection: Hashable {
    case plan(String)
    case pull(PullID)
}

enum ReviewPush: Hashable {
    case target(ReviewNavigation, id: UUID = UUID())
    case plan(ReviewDestination, id: UUID = UUID())

    /// A second visit to the same review can own an independent editor.
    var id: UUID {
        switch self {
            case let .target(_, id), let .plan(_, id): id
        }
    }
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
                returnTo = nil
                stackReturn = nil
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

    let id = UUID()
    var topID: UUID {
        path.last?.id ?? id
    }

    let columns = ReviewColumns()
    var returnTo: UUID?
    struct StackReturn {
        let source: UUID
        let page: UUID
    }

    var stackReturn: StackReturn?
    private var inLibrary = true
    private var parkedDiscussion: UUID?
    private var parkedThread: UUID?
    private var libraryRequest: UUID?

    /// Parking remembers the current request. A later tap on a thread opens
    /// the same panel again, even if it never stopped being presented.
    var focus: ReviewPane {
        guard selection != nil else { return .library }
        // On a tablet the reader may still be visible alongside the library.
        // Opening a new thread there should reveal the requested editor.
        if inLibrary,
           columns.discussionRequest == nil || columns.discussionRequest == libraryRequest
        {
            return .library
        }
        if let request = columns.discussionRequest,
           request != parkedDiscussion
        {
            return columns.hasThread && request != parkedThread ? .thread : .discussion
        }
        return .review
    }

    func visit(_ pane: ReviewPane) {
        inLibrary = pane == .library
        libraryRequest = inLibrary ? columns.discussionRequest : nil
        if pane != .library {
            if pane == .discussion || pane == .thread {
                parkedThread = pane == .discussion ? columns.discussionRequest : nil
            }
            parkedDiscussion = pane == .review ? columns.discussionRequest : nil
        }
    }

    func resume() {
        inLibrary = false
    }

    var request: Request?
    var checkCurrentLink = false
    var pinned: PullDestination?
    var inboxRowID: InboxEntry.ID?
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
    var settings: SettingsNavigation?
    var preview: ReviewPreview?

    func showListedPlan(_ id: String) {
        // Reselecting the same plan must also exit a nested destination or draft.
        selection = .plan(id)
        clearInboxRoute()
        request = nil
        pinned = nil
        resumeOnOpen = nil
        path = []
        opening = UUID()
        visit(.review)
    }

    func open(_ url: URL) {
        guard let link = ReviewLink(url) else {
            message = "Check the plan, pull request, version or discussion link."
            return
        }
        open(link)
    }
}

extension LibraryTab {
    func offlineContext(
        connection: ReviewSession.Connection,
        inboxFailure: (any Error)?,
        listingFailure: (any Error)?,
        hasPlans: Bool,
        hasInboxRows: @autoclosure () -> Bool,
        listings: [PullListing],
    ) -> OfflineToast.Context? {
        // The index can succeed even when the separate inbox request times out.
        if !connection.isOffline {
            let failure = self == .home ? inboxFailure : listingFailure
            guard case .current = connection, let failure,
                  ReviewSession.isOffline(failure) else { return nil }
        }
        // Home falls back to the local plans when the inbox has no rows.
        let saved = hasPlans ||
            (self == .home ? hasInboxRows() : listings.contains { !$0.pulls.isEmpty })
        return saved ? .library : .emptyLibrary
    }
}

struct LibraryWindow: View {
    let session: ReviewSession
    let shelf: ReviewShelf
    private var navigation: ReviewNavigation {
        shelf.active
    }

    let inspect: (() -> Void)?
    let forget: () async throws -> Void
    @Environment(\.scenePhase) private var scene
    #if targetEnvironment(macCatalyst)
        @Environment(\.openWindow) private var openWindow
        @Environment(\.settingsWindow) private var settingsWindow
    #endif
    @State private var sceneID: String?
    @State private var home = InboxModel()
    @State private var tab = LibraryTab.home
    @State private var query = ""
    @State private var pullFailure: (any Error)?
    private var authorized: [PullListing] {
        session.savedListings
            .filter { session.pullRegistrations?.contains($0.repository.registration) == true }
    }

    private var reviews: [ReviewSummary] {
        session.reviews.filter { $0.matchesLibraryQuery(query) }
    }

    var body: some View {
        @Bindable var navigation = shelf.active
        Group {
            if session.paired {
                library.environment(\.reviewSyntax, ReviewSyntax(session))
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
        .onChange(of: session.inboxAccess) {
            // Source failures and a pending reminder may identify a removed
            // checkout even when that checkout contributed no visible row.
            home = InboxModel()
            pullFailure = nil
            shelf.retire(
                plans: Set(session.reviews.map(\.id)),
                registrations: session.pullRegistrations ?? [],
            )
        }
        .onChange(of: session.paired) { _, paired in
            if !paired {
                shelf.reset()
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
        .sheet(isPresented: $navigation.pasting) { PasteReviewLink(shelf: shelf) }
        #if targetEnvironment(macCatalyst)
            // A restored Settings window may report its ID after a reader is
            // already key. Retry the tap even if focus never changes again.
            .onChange(of: settingsWindow?.sceneID) { deliver() }
            .onReceive(NotificationCenter.default
                .publisher(for: UIWindow.didBecomeKeyNotification)) { _ in deliver() }
        #else
                .sheet(item: $navigation.settings) { settings in
                    ReviewSettings(
                        navigation: settings,
                        session: session,
                        inspect: inspect,
                        forget: forget,
                    )
                }
        #endif
    }

    private func deliver() {
        guard scene == .active, let sceneID, let delivery = session.inboxTarget else { return }
        #if targetEnvironment(macCatalyst)
            let settings = settingsWindow?.sceneID
        #else
            let settings: String? = nil
        #endif
        guard ReviewRecipient.choose(
            delivery.sceneID,
            among: ReviewRecipient.connected,
            settings: settings,
        ) == sceneID else { return }
        session.inboxTarget = nil
        home.reminder = nil
        shelf.open(delivery.target, session: session)
    }

    private func sync(offlineNotice: Bool) -> InboxStatus {
        func issue(_ error: any Error) -> String? {
            offlineNotice && ReviewSession.isOffline(error) ? nil : explanation(error)
        }
        let inbox = session.inboxFailure.flatMap(issue)
        let listing = pullFailure.flatMap(issue).map { "Couldn’t refresh pull requests. " + $0 }
        let problems = [home.problem, inbox, listing]
            .compactMap(\.self) + authorized.compactMap { listing in
                listing.issue.map { "\(listing.repository.name) · \($0)" }
            }
        return InboxStatus(
            connection: session.connection,
            showingSaved: session.showingSavedInbox,
            page: session.inboxPage,
            problems: problems,
            offlineNotice: offlineNotice,
        )
    }

    private func openRecoveredText() {
        #if targetEnvironment(macCatalyst)
            settingsWindow?.savedTextGeneration = session.generation
            openWindow(value: SettingsWindowID.settings)
        #else
            navigation.settings = SettingsNavigation(open: .savedText)
        #endif
    }

    private func openListed(_ identity: LibraryIdentity) {
        shelf.open(identity.target, session: session, listed: true)
    }

    private func refreshLibrary() async {
        home.problem = nil
        await session.refresh()
    }

    private var offline: OfflineToast? {
        guard let context = tab.offlineContext(
            connection: session.connection,
            inboxFailure: session.inboxFailure,
            listingFailure: pullFailure,
            hasPlans: !session.reviews.isEmpty,
            hasInboxRows: !home.rows(session).isEmpty,
            listings: authorized,
        ) else { return nil }
        return OfflineToast(context: context, retry: refreshLibrary)
    }

    private var library: some View {
        @Bindable var navigation = shelf.active
        let notice = offline
        let status = sync(offlineNotice: notice != nil)
        let index = ReviewListIndex(listings: authorized, plans: session.reviews)
        return ReviewSplit(navigation: navigation, shelf: shelf, index: index) {
            LibraryBrowser(tab: $tab, selection: $navigation.selection, query: $query) { page in
                if !session.recoveredText.isEmpty {
                    Button("Check recovered text", action: openRecoveredText)
                }
                if page == .home {
                    HomeInbox(
                        session: session,
                        model: home,
                        query: query,
                        reviews: reviews,
                        status: status,
                        open: { target, id in shelf.open(target, session: session, row: id) },
                        openListed: openListed,
                        outbox: { id, association in shelf.outbox(
                            id,
                            association: association,
                        ) },
                    )
                } else {
                    ForEach(authorized, id: \.repository.registration) { listing in
                        PullSection(listing: listing, query: query, open: openListed)
                    }
                    SidebarPlans(
                        reviews: reviews,
                        query: query,
                        checked: session.checked != nil,
                        open: openListed,
                    )
                }
            }
            .modifier(LibraryNotice(notice: notice, shared: session.connection.isOffline))
            .reviewListPreviews(index, navigation: navigation, open: openListed)
            .refreshable { await refreshLibrary() }
            .task(id: [session.pullRefresh, session.inboxAccess, session.localCodeRefresh]) {
                await home.loadLocalDrafts(session)
            }
            .toolbar {
                LibraryActions(
                    tab: tab,
                    open: { navigation.pasting = true },
                    status: status,
                    access: session.inboxAccess,
                    refresh: refreshLibrary,
                    settings: { navigation.settings = SettingsNavigation() },
                )
            }
        } detail: {
            OpenReaders(shelf: shelf) { branch in
                BranchReader(session: session, shelf: shelf, navigation: branch)
                    .modifier(ReviewWorkspace(columns: branch.columns))
            }
        }
        .task(id: session.pullRefresh) {
            guard session.pullRegistrations != nil else { return }
            let access = session.inboxAccess
            do {
                _ = try await session.pullListings()
                guard !Task.isCancelled, access == session.inboxAccess else { return }
                pullFailure = nil
            } catch {
                if !Task.isCancelled, access == session.inboxAccess {
                    pullFailure = error
                }
            }
        }
    }
}

private struct BranchReader: View {
    let session: ReviewSession
    let shelf: ReviewShelf
    @Bindable var navigation: ReviewNavigation

    var body: some View {
        NavigationStack(path: $navigation.path) {
            selected(navigation)
                .modifier(ReviewBackButton(
                    shelf: shelf,
                    navigation: navigation,
                    pageID: navigation.id,
                ))
                .navigationDestination(for: ReviewPush.self) { next in
                    Group {
                        switch next {
                            case let .target(target, _): selected(target)
                            case let .plan(destination, _): LinkedPlan(
                                    session: session,
                                    destination: destination,
                                )
                        }
                    }
                    .modifier(ReviewBackButton(
                        shelf: shelf,
                        navigation: navigation,
                        pageID: next.id,
                    ))
                }
        }
    }

    private func pull(
        _ id: PullID,
        pinned: PullDestination?,
        resume: UUID? = nil,
        inbox: ReviewNavigation? = nil,
    ) -> some View {
        PullDetail(
            session: session,
            id: id,
            pinned: pinned,
            verifyCurrentBeforeReading: pinned == nil && inbox?.checkCurrentLink == true,
            requiredRegistration: inbox?.inboxRegistration,
            resolved: { registration in
                if inbox === navigation {
                    shelf.resolved(navigation, id: id, registration: registration)
                }
            },
            inboxCode: inbox?.inboxCode,
            resumeOnOpen: resume,
        )
    }

    @ViewBuilder private func selected(_ navigation: ReviewNavigation) -> some View {
        switch navigation.selection {
            case let .pull(id):
                pull(
                    id,
                    pinned: navigation.pinned,
                    resume: navigation.resumeOnOpen,
                    inbox: navigation,
                )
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

    var body: some View {
        VStack(alignment: .leading) {
            switch session.connection {
                case .unpaired: EmptyView()
                case .checking: Text("Checking connection…")
                case .current: Text("Connected")
                case let .interrupted(error):
                    Label(
                        session
                            .checked == nil ? "Waiting for the first sync" : "Showing saved data",
                        systemSymbol: .exclamationmarkTriangle,
                    )
                    Text(explanation(error))
                    if case .differentBuild = error as? ReviewClientError {
                        ReviewUpdateButton()
                        Button("Retry") { Task { await session.refresh() } }
                    }
            }
            if let date = session.checked {
                Text("Last synced \(date.formatted(date: .abbreviated, time: .shortened))")
                    .foregroundStyle(.secondary)
            }
        }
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
                Text("To recover drafts, open Settings → Saved Text.")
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

    var body: some View {
        if session.pullRegistrations?.contains(association.registration) == true {
            PlanValidation(
                refresh: session.pullRefresh,
                validate: { try await session.validate(association, reviewID: summary.id) },
                makeReader: {
                    DiscussionReader(
                        session: session,
                        reviewID: summary.id,
                        model: ReviewDetailModel(),
                        association: association,
                    )
                },
                detail: { reader in
                    ReviewDetail(
                        session: session,
                        summary: summary,
                        navigation: navigation,
                        reader: reader,
                    )
                },
                unavailable: { unavailable(explanation($0)) },
            )
        } else {
            unavailable("Check that the original repository is enabled on the mini.")
        }
    }

    private func unavailable(_ reason: String) -> some View {
        ContentUnavailableView {
            Label("Registered plan unavailable", systemSymbol: .exclamationmarkTriangle)
        } description: {
            Text(reason)
            Text(
                "Open Settings → Saved Text to recover your draft. Choose a new destination before sending it elsewhere.",
            )
        } actions: {
            Button("Refresh") { Task { await session.refresh() } }
            Link("Open on GitHub", destination: association.id.url)
        }.onAppear { location?.pending = nil }
    }
}

/// Remove protected content while access is uncertain. A timeout can coincide
/// with a failed local save, so retain its editor until the same binding passes
/// validation again. Losing the registration removes this entire owner.
struct PlanValidation<Detail: View, Unavailable: View>: View {
    let refresh: UUID
    let validate: @MainActor () async throws -> Void
    let makeReader: @MainActor () -> DiscussionReader
    let detail: (DiscussionReader) -> Detail
    let unavailable: (any Error) -> Unavailable

    private enum Access {
        case checking
        case verified(DiscussionReader)
        case failed(any Error, retained: DiscussionReader?)

        var reader: DiscussionReader? {
            switch self {
                case .checking: nil
                case let .verified(reader), let .failed(_, reader?): reader
                case .failed(_, nil): nil
            }
        }
    }

    @State private var access = Access.checking

    private func isTemporary(_ error: any Error) -> Bool {
        // The mini can be reachable but unable to acquire the plan lock.
        // A denied, retired or changed registration must release the editor.
        if case let ReviewClientError.server(status) = error {
            return status == 408 || status == 429 || (500 ... 599).contains(status)
        }
        return ReviewSession.isOffline(error)
    }

    var body: some View {
        Group {
            switch access {
                case .checking: ProgressView("Checking the registered plan")
                case let .verified(reader): detail(reader)
                case let .failed(error, _): unavailable(error)
            }
        }
        .reviewRead(id: refresh) {
            do {
                try await validate()
                guard !Task.isCancelled else { return }
                access = .verified(access.reader ?? makeReader())
            } catch {
                guard !Task.isCancelled else { return }
                access = .failed(
                    error,
                    retained: isTemporary(error) ? access.reader : nil,
                )
            }
        }
    }
}

struct ReviewRecipient {
    let id: String
    let active: Bool
    let key: Bool

    @MainActor static var connected: [Self] {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.map {
            ReviewRecipient(
                id: $0.session.persistentIdentifier,
                active: $0.activationState == .foregroundActive,
                key: $0.windows.contains(where: \.isKeyWindow),
            )
        }
    }

    static func choose(
        _ preferred: String?,
        among windows: [Self],
        settings: String? = nil,
    ) -> String? {
        // A targeted scene can still be activating after a cold launch.
        // Leave its tap pending even if another reader is already active.
        // A tap addressed to Settings follows the reader it brings forward.
        if let preferred, preferred != settings,
           let target = windows.first(where: { $0.id == preferred })
        {
            return target.active ? preferred : nil
        }
        let active = windows.filter(\.active)
        let key = active.filter(\.key)
        let candidates = key.isEmpty ? active : key
        return candidates.filter { $0.id != settings }.map(\.id).min() ?? candidates.first?.id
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

/// The native Back history menu can skip over an earlier unfinished editor.
/// While one is open, cross at most one destination at a time.
private struct ReviewBackButton: ViewModifier {
    let shelf: ReviewShelf
    let navigation: ReviewNavigation
    let pageID: UUID

    func body(content: Content) -> some View {
        let protect = navigation.topID == pageID &&
            (shelf
                .hasReturnLink(navigation) ||
                (!navigation.path.isEmpty && navigation.columns.hasPendingEdits))
        content
            .environment(\.reviewPageID, pageID)
            .navigationBarBackButtonHidden(protect)
            .toolbar {
                if protect {
                    ToolbarItem(placement: .topBarLeading) {
                        Button("Back", systemSymbol: .chevronBackward) {
                            shelf.back(from: navigation, pageID: pageID)
                        }
                    }
                }
            }
    }
}
