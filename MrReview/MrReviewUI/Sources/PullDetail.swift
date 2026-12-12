import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct PullDetail: View {
    let session: ReviewSession
    let id: PullID
    let pinned: PullDestination?
    var verifyCurrentBeforeReading = false
    var requiredRegistration: UUID?
    var inboxCode: InboxCodeTarget?
    @State private var revealedInbox = false
    var resumeOnOpen: UUID?
    @State private var resumeIntent: UUID?
    @State private var resumeAfterRefresh = false
    @State private var reader: PullReader?
    @State private var offeredCopy: PullReview?
    @State private var preview: PullReviewStart?
    @State private var descriptionState = ReviewProseState()
    @State private var changed = false
    @State private var failure: String?
    @State private var request = UUID()
    @State private var current = false
    @State private var loading = false
    @State private var opened: UUID?
    @State private var readAt: Date?
    @Environment(\.reviewStyle) private var style
    @Environment(\.windowLocation) private var location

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
            if let reader,
               session.pullRegistrations?.contains(reader.review.repository.registration) == true
            {
                PullFeed(
                    reader: reader,
                    patch: {
                        try await session.pullPatch(reader.review, fileID: $0, context: $1)
                    },
                    image: { try await session.pullImage(reader.review, fileID: $0, side: $1)
                    },
                )
                .modifier(PullViewers(reader: reader, refresh: session.ruleRefresh))
                .modifier(ProgressControls.pull(
                    session: session,
                    reader: reader,
                    resume: resumeIntent,
                    latest: { resumeAfterRefresh = true; refresh() },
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
                .id(ObjectIdentifier(reader))
                .task(id: session.pullRefresh) {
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
                .task(id: session.ruleRefresh) {
                    let current = session.ruleRefresh
                    guard reader.lastRuleRefresh != current else { return }
                    if reader.lastRuleRefresh != nil {
                        await reader.invalidateRules()
                    }
                    if !Task.isCancelled {
                        reader.lastRuleRefresh = current
                    }
                }
                .safeAreaInset(edge: .top) { status(reader) }
            } else if let preview,
                      session.pullRegistrations?.contains(preview.repository.registration) == true
            {
                PullPreview(
                    session: session,
                    start: preview,
                    descriptionState: descriptionState,
                    target: current ? nil : pinned?.fileID,
                    failure: failure,
                    retry: { request = UUID() },
                )
                .id(preview.page.request)
            } else if loading || (reader == nil && failure == nil) {
                if pinned == nil, let latest {
                    VStack(alignment: .leading, spacing: style.reader.spacing) {
                        Text(verbatim: latest.title).font(ReviewFont.title2.bold())
                        Text(
                            "Last listed · \(latest.headRef) (\(latest.head.prefix(8))) → \(latest.baseRef)",
                        )
                        .font(ReviewFont.caption)
                        ProgressView("Preparing comparison")
                    }
                    .padding()
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                } else {
                    ProgressView("Opening pull request")
                }
            } else {
                ContentUnavailableView {
                    Label("Pull request unavailable", systemSymbol: .exclamationmarkTriangle)
                } description: {
                    Text(failure ??
                        "This repository is no longer enabled. Check the library on the mini.")
                } actions: {
                    Button("Retry") { request = UUID() }
                    if let offeredCopy, permits(offeredCopy.repository.registration) {
                        Text(offeredCopy.metadata.issue ?? "Saved comparison")
                        Button("Read saved comparison") {
                            guard permits(offeredCopy.repository.registration) else { return }
                            reader = makeReader(offeredCopy, nil)
                            self.offeredCopy = nil
                        }
                    }
                    if pinned != nil {
                        Button("Open current comparison") { refresh() }
                    }
                    Link("Open on GitHub", destination: id.url)
                }.onAppear { location?.pending = nil }
            }
        }
        .navigationTitle("#\(id.number)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Open current comparison", systemSymbol: .arrowClockwise, action: refresh)
                .disabled(loading)
        }
        .onChange(of: session.pullRegistrations) { _, sources in
            if let registration = reader?.review.repository.registration ?? preview?.repository
                .registration,
               sources?.contains(registration) != true
            {
                reader = nil
                preview = nil
                opened = nil
                failure = "This repository is no longer enabled."
            }
        }
        .task(id: request) { await open(request) }
    }

    @ViewBuilder private func status(_ reader: PullReader) -> some View {
        if let readAt {
            Text(
                "Opened \(readAt.formatted())",
            )
            .font(ReviewFont.caption)
        }
        if loading {
            ProgressView("Checking comparison")
        }
        if let failure {
            Text(failure).font(ReviewFont.caption)
            Button("Retry") { request = UUID() }
        }
        if changed || (latest != nil && latest != reader.review.metadata.summary) {
            Button("Pull request changed · Open current comparison", action: refresh)
        } else if pinned != nil, !current {
            Text("Linked comparison").font(ReviewFont.caption)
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
            rules: .live(session, review: review),
            discussion: .live(session, review),
            viewerService: .live(session, review: review),
            documents: .live(session, review: review),
            descriptionState: descriptionState,
        )
    }

    private func refresh() {
        current = true
        request = UUID()
    }

    private func open(_ token: UUID) async {
        guard token != opened else { return }
        loading = true
        failure = nil
        let target = current ? nil : pinned
        preview = nil
        offeredCopy = nil
        if reader == nil, !current,
           let saved = try? await session.savedPullReview(id, pinned: target),
           permits(saved.repository.registration)
        {
            guard !Task.isCancelled, token == request else { return }
            if verifyCurrentBeforeReading {
                // A general chat link promises the current PR. Let the owner
                // opt into a dated copy if the mini cannot verify it.
                offeredCopy = saved
            } else {
                resumeIntent = resumeOnOpen
                reader = makeReader(saved, target)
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
            guard permits(value.repository.registration) else { throw InboxRouteError.missing }
            preview = nil
            offeredCopy = nil
            if let reader, !reader.update(value) {
                // The owner may already be typing in the saved comparison.
                // Only an explicit switch can replace it.
                if !current {
                    changed = true
                    opened = token
                    loading = false
                    return
                }
                self.reader = makeReader(value, target)
            } else if reader == nil {
                reader = makeReader(value, target)
            }
            changed = false
            if resumeAfterRefresh {
                resumeIntent = UUID()
                resumeAfterRefresh = false
            } else {
                resumeIntent = opened == nil ? resumeOnOpen : nil
            }
            opened = token
            readAt = Date()
        } catch {
            guard !Task.isCancelled, token == request else { return }
            if offeredCopy != nil {
                preview = nil
            }
            if !(error is URLError) {
                offeredCopy = nil
            }
            failure =
                "Check that \(id.repository) is enabled on the mini and this comparison is available. " +
                explanation(error)
        }
        loading = false
    }
}
