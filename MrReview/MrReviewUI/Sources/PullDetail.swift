import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

/// A reconnect starts a new read. A failed Open latest or Resume must
/// never navigate the reviewer away from the line they kept reading.
struct PullOpenRequest: Equatable {
    enum Intent: Equatable {
        case read
        case latest
        case resume(ReviewResume)
    }

    private let id = UUID()
    var intent: Intent = .read

    var opensLatest: Bool {
        intent != .read
    }

    var resume: ReviewResume? {
        switch intent {
            case .read, .latest: nil
            case let .resume(request): request
        }
    }

    @MainActor func retry() -> Self {
        Self(intent: resume?.cancelled == true ? .read : intent)
    }

    func target(_ pinned: PullDestination?, leftLink: Bool) -> PullDestination? {
        opensLatest || leftLink ? nil : pinned
    }
}

struct PullDetail: View {
    let session: ReviewSession
    let id: PullID
    let pinned: PullDestination?
    var verifyCurrentBeforeReading = false
    var requiredRegistration: UUID?
    var resolved: ((UUID) -> Void)?
    var inboxCode: InboxCodeTarget?
    @State private var revealedInbox = false
    var resumeOnOpen: UUID?
    @State private var resumeIntent: UUID?
    @State private var reader: PullReader?
    @State private var offeredCopy: SavedPullReview?
    @State private var savedAt: Date?
    @State private var preview: PullReviewStart?
    @State private var descriptionState = ReviewProseState()
    @State private var offer: PullVersionOffer?
    @State private var checkedListing: PullSummary?
    @State private var leftLink = false
    @State private var failure: (any Error)?

    private var offline: Bool {
        failure.map(ReviewSession.isOffline) == true
    }

    private var explanationForFailure: String? {
        guard let failure else { return nil }
        if offline {
            return offeredCopy == nil ? "Can’t reach the mini. Reconnect to load this comparison." :
                "Can’t reach the mini to check the latest version."
        }
        if failure is InboxRouteError {
            return "This repository is no longer enabled."
        }
        return explanation(failure)
    }

    @State private var request = PullOpenRequest()
    @State private var loading = false
    @State private var opened: PullOpenRequest?
    @State private var readAt: Date?
    @Environment(\.openingReview) private var openingReview
    @Environment(\.reviewStyle) private var style
    @Environment(\.windowLocation) private var location

    private var resolvedRegistration: UUID? {
        reader?.review.repository.registration ?? preview?.repository.registration
            ?? offeredCopy?.review.repository.registration
    }

    private var latest: PullSummary? {
        Self.listedSummary(
            id,
            registration: reader?.review.repository
                .registration ?? requiredRegistration ?? pinned?.registration,
            listings: session.savedListings,
            allowed: session.pullRegistrations ?? [],
        )
    }

    static func listedSummary(
        _ id: PullID,
        registration: UUID?,
        listings: [PullListing],
        allowed: Set<UUID>,
    ) -> PullSummary? {
        let matches = listings.filter {
            !$0.denied && allowed.contains($0.repository.registration)
                && (registration == nil || registration == $0.repository.registration)
                && $0.repository.name.lowercased() == id.repository.lowercased()
        }
        guard matches.count == 1 else { return nil }
        return matches[0].pulls.first { $0.id == id }
    }

    var body: some View {
        Group {
            if !openingReview, let reader,
               session.pullRegistrations?.contains(reader.review.repository.registration) == true
            {
                PullFeed(
                    reader: reader,
                    readAt: readAt,
                    patch: {
                        try await session.pullPatch(reader.review, fileID: $0, context: $1)
                    },
                    image: { try await session.pullImage(reader.review, fileID: $0, side: $1)
                    },
                )
                .modifier(PullViewers(reader: reader, refresh: session.ruleRefresh))
                .toolbar {
                    PullVersionToolbar(
                        reader: reader,
                        offer: offer,
                        loading: loading,
                        open: refresh,
                    )
                }
                .modifier(ProgressControls.pull(
                    session: session,
                    reader: reader,
                    resume: resumeIntent,
                    latest: { request = PullOpenRequest(intent: .resume($0)) },
                ))
                .modifier(ShowingReview(
                    generation: session.generation,
                    awaitingTarget: { reader.awaitingLink },
                    hideDiscussion: {
                        guard let code = reader.code, code.presented else { return nil }
                        code.presented = false
                        return { code.presented = true }
                    },
                    read: { reader.windowLink },
                    onRead: session.supportsOpenReceipts == false ? nil : {
                        await session.recordPullOpen(
                            reader.review.metadata.summary.id,
                            registration: reader.review.repository.registration,
                        )
                    },
                ))
                .reviewRead(id: DiscussionRead(
                    comparison: reader.review.diff.id,
                    refresh: session.pullRefresh,
                )) {
                    await reader.code?.refresh()
                    if !Task.isCancelled {
                        reader.openLinkedThread()
                        if let inboxCode,!revealedInbox,
                           reader.code?.state != nil || reader.code?.issue != nil
                        {
                            revealedInbox = true
                            reader.revealInbox(inboxCode)
                        }
                    }
                }
                .reviewRead(id: session.ruleRefresh) {
                    let current = session.ruleRefresh
                    guard reader.lastRuleRefresh != current else { return }
                    if reader.lastRuleRefresh != nil {
                        await reader.invalidateRules()
                    }
                    if !Task.isCancelled {
                        reader.lastRuleRefresh = current
                    }
                }
                .reviewRead(id: reader.readyMetadata) {
                    reader.applyPendingMetadata()
                }
                .reviewRead(
                    id: ListingRead(listing: listingToCheck, refresh: session.pullRefresh),
                    priority: .utility,
                ) {
                    if let listing = listingToCheck {
                        await check(listing, reader: reader, token: request)
                    }
                }
                .safeAreaInset(edge: .top, spacing: 0) { status }
                .modifier(ReviewToastHost(
                    session: session,
                    context: .pull(
                        saved: savedAt ?? readAt,
                        discussion: reader.code?.feedback != nil,
                    ),
                    source: .pull(reader.destination()),
                    interrupted: offline || reader.code?.offline == true,
                ))
                .id(ObjectIdentifier(reader))
            } else if !openingReview, let preview,
                      session.pullRegistrations?.contains(preview.repository.registration) == true
            {
                PullPreview(
                    session: session,
                    start: preview,
                    descriptionState: descriptionState,
                    target: request.target(pinned, leftLink: leftLink)?.fileID,
                    failure: explanationForFailure,
                    retry: { request = request.retry() },
                )
                .id(preview.page.request)
            } else if openingReview || loading || (reader == nil && failure == nil) {
                if pinned == nil, let latest {
                    VStack(alignment: .leading, spacing: style.reader.spacing) {
                        PullTitle(summary: latest, files: nil)
                        Text(
                            "Last listed · \(latest.headRef) (\(latest.head.prefix(8))) → \(latest.baseRef)",
                        )
                        .font(ReviewFont.caption)
                        ProgressView("Preparing comparison")
                    }
                    .padding(style.diff.margin)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    ProgressView("Opening pull request")
                }
            } else {
                ContentUnavailableView {
                    Label("Pull request unavailable", systemSymbol: .exclamationmarkTriangle)
                } description: {
                    Text(explanationForFailure ??
                        "This repository is no longer enabled. Check the library on the mini.")
                } actions: {
                    Button("Retry") { request = request.retry() }
                    if let offeredCopy, permits(offeredCopy.review.repository.registration) {
                        Text("Saved \(offeredCopy.saved.formatted())")
                        Button("Read saved comparison") {
                            guard permits(offeredCopy.review.repository.registration)
                            else { return }
                            savedAt = offeredCopy.saved
                            reader = makeReader(offeredCopy.review, nil)
                            self.offeredCopy = nil
                        }
                    }
                    if pinned != nil {
                        Button("Open latest") { refresh() }
                    }
                    Link("Open on GitHub", destination: id.url)
                }.onAppear { location?.pending = nil }
            }
        }
        .navigationTitle("#\(id.number)")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: resolvedRegistration, initial: true) { _, registration in
            if let registration, permits(registration) {
                resolved?(registration)
            }
        }
        .onChange(of: latest) { _, listing in
            if checkedListing != listing {
                checkedListing = nil
            }
        }
        .onChange(of: session.pullRegistrations) { _, sources in
            if let registration = reader?.review.repository.registration ?? preview?.repository
                .registration,
               sources?.contains(registration) != true
            {
                reader = nil
                offer = nil
                checkedListing = nil
                preview = nil
                opened = nil
                savedAt = nil
                failure = InboxRouteError.missing
            }
        }
        .onChange(of: session.pullRefresh) {
            // A successful reconnect need not change the listing. Revalidate
            // the exact request, including a link to an older comparison.
            if offline, !loading {
                request = reader == nil ? request.retry() : PullOpenRequest()
            }
        }
        .reviewRead(id: request) { await open(request) }
    }

    private var status: some View {
        VStack(spacing: 0) {
            if !offline, let message = explanationForFailure {
                Text(verbatim: message).font(ReviewFont.caption)
                Button("Retry") { request = request.retry() }
            }
            if pinned != nil, !leftLink {
                Text("Linked comparison").font(ReviewFont.caption)
            }
        }
    }

    private struct DiscussionRead: Equatable {
        let comparison: String
        let refresh: UUID
    }

    private struct ListingRead: Equatable {
        let listing: PullSummary?
        let refresh: UUID
    }

    private var listingToCheck: PullSummary? {
        guard opened == request || failure != nil, !loading, let latest, latest != checkedListing,
              latest != (offer?.latest ?? reader?.pendingMetadata ?? reader?.review)?.metadata
                  .summary
        else { return nil }
        return latest
    }

    private func check(_ listing: PullSummary, reader: PullReader, token: PullOpenRequest) async {
        // A changed title, a push and a stale listing all look alike here.
        // Ask once per listing. Failed background checks leave reading intact.
        guard let value = try? await session.pullReview(id, fresh: true),
              !Task.isCancelled, token == request, !loading, self.reader === reader,
              listing == latest, permits(value.repository.registration),
              let action = try? reader.receive(
                  value,
                  opening: false,
                  linked: pinned != nil && !leftLink,
              )
        else { return }
        checkedListing = listing
        if failure != nil, pinned == nil || leftLink {
            // A reconnect can validate the saved reader after its first open
            // failed. A successful live read cannot validate a broken link.
            failure = nil
            opened = token
        }
        if case let .offer(update) = action {
            offer = update
        } else {
            offer = nil
        }
    }

    private func permits(_ source: UUID) -> Bool {
        (requiredRegistration == nil || requiredRegistration == source)
            && session.pullRegistrations?.contains(source) == true
    }

    private func makeReader(_ review: PullReview, _ target: PullDestination?) -> PullReader {
        PullReader(
            review,
            pinned: target,
            descriptionState: descriptionState,
            connect: { [session] in .live(session, $0) },
        )
    }

    private func refresh() {
        request = PullOpenRequest(intent: .latest)
    }

    private func open(_ token: PullOpenRequest) async {
        guard token != opened else { return }
        let startedAfter = session.pullRefresh
        loading = true
        if !offline {
            failure = nil
        }
        let current = token.opensLatest
        let target = token.target(pinned, leftLink: leftLink)
        let listing = latest
        preview = nil
        offeredCopy = nil
        if reader == nil, !current, !leftLink,
           let saved = try? await session.savedPullReview(id, pinned: target),
           permits(saved.review.repository.registration)
        {
            guard !Task.isCancelled, token == request else { return }
            if verifyCurrentBeforeReading {
                // A general chat link promises the current PR. Let the owner
                // opt into a dated copy if the mini cannot verify it.
                offeredCopy = saved
            } else {
                resumeIntent = resumeOnOpen
                savedAt = saved.saved
                reader = makeReader(saved.review, target)
            }
        }
        do {
            let value = try await session.pullReview(
                id,
                pinned: target,
                fresh: verifyCurrentBeforeReading || current,
            ) { start in
                guard !Task.isCancelled, token == request, reader == nil,
                      permits(start.repository.registration) else { return }
                preview = start
            }
            guard !Task.isCancelled, token == request else { return }
            if token.resume?.cancelled == true {
                opened = token
                loading = false
                return
            }
            guard permits(value.repository.registration) else { throw InboxRouteError.missing }
            preview = nil
            offeredCopy = nil
            failure = nil
            if current || verifyCurrentBeforeReading, target == nil {
                checkedListing = listing
            }
            if let reader {
                switch try reader.receive(value, opening: current, linked: target != nil) {
                    case .updated: break
                    case let .offer(update):
                        offer = update
                        opened = token
                        loading = false
                        return
                    case .replace:
                        let replacement = makeReader(value, nil)
                        if token.resume == nil {
                            replacement.continueReading(from: reader)
                        }
                        self.reader = replacement
                }
            } else {
                reader = makeReader(value, target)
            }
            if current {
                leftLink = true
            }
            offer = nil
            if let resume = token.resume {
                resumeIntent = resume.id
            } else {
                resumeIntent = opened == nil ? resumeOnOpen : nil
            }
            opened = token
            savedAt = nil
            readAt = Date()
        } catch {
            guard !Task.isCancelled, token == request else { return }
            if offeredCopy != nil {
                preview = nil
            }
            if !ReviewSession.isOffline(error) {
                offeredCopy = nil
            }
            failure = error
            // A reconnect can finish while this older request is still in
            // flight. Retry once against the newer library in that order too.
            if offline, session.pullRefresh != startedAfter {
                request = reader == nil ? request.retry() : PullOpenRequest()
            }
        }
        loading = false
    }
}
