import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct PullDetail: View {
    let session: ReviewSession
    let id: PullID
    let pinned: PullDestination?
    let latest: PullSummary?
    var requiredRegistration: UUID?
    var inboxCode: InboxCodeTarget?
    @State private var revealedInbox = false
    var resumeOnOpen: UUID?
    @State private var resumeIntent: UUID?
    @State private var resumeAfterRefresh = false
    @State private var reader: PullReader?
    @State private var failure: String?
    @State private var request = UUID()
    @State private var current = false
    @State private var loading = false
    @State private var opened: UUID?
    @State private var readAt: Date?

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
                .modifier(ProgressControls.pull(
                    session: session,
                    reader: reader,
                    resume: resumeIntent,
                    latest: { resumeAfterRefresh = true; refresh() },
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
            } else if loading || (reader == nil && failure == nil) {
                ProgressView("Opening pull request")
            } else {
                ContentUnavailableView {
                    Label("Pull request unavailable", systemSymbol: .exclamationmarkTriangle)
                } description: {
                    Text(failure ??
                        "This repository is no longer enabled. Check the library on the mini.")
                } actions: {
                    Button("Retry") { request = UUID() }
                    if pinned != nil {
                        Button("Open current comparison") { refresh() }
                    }
                    Link("Open on GitHub", destination: id.url)
                }
            }
        }
        .navigationTitle("#\(id.number)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            Button("Open current comparison", systemSymbol: .arrowClockwise, action: refresh)
                .disabled(loading)
        }
        .onChange(of: session.pullRegistrations) { _, sources in
            if let registration = reader?.review.repository.registration,
               sources?.contains(registration) != true
            {
                reader = nil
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
            .font(.caption)
        }
        if loading {
            ProgressView("Checking comparison")
        }
        if let failure {
            Text(failure).font(.caption)
        }
        if let latest, latest != reader.review.metadata.summary {
            Button("Pull request changed · Open current comparison", action: refresh)
        } else if pinned != nil, !current {
            Text("Linked comparison").font(.caption)
        }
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
        do {
            let value: PullReview = if let target {
                try await session.pullReview(target)
            } else {
                try await session.pullReview(id)
            }
            guard !Task.isCancelled, token == request else { return }
            if let requiredRegistration,
               requiredRegistration != value.repository
                   .registration
            {
                throw InboxRouteError.missing
            }
            if resumeAfterRefresh {
                resumeIntent = UUID()
                resumeAfterRefresh = false
            } else {
                resumeIntent = opened == nil ? resumeOnOpen : nil
            }
            opened = token
            readAt = Date()
            if reader?.review != value {
                reader = PullReader(
                    value,
                    pinned: target,
                    rules: .live(session, review: value),
                    discussion: .live(session, value),
                )
            }
        } catch {
            guard !Task.isCancelled, token == request else { return }
            failure =
                "Check that \(id.repository) is enabled on the mini and this comparison is available. " +
                explanation(error)
        }
        loading = false
    }
}
