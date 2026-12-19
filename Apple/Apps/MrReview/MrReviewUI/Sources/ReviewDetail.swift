import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

typealias FigureLoader = @MainActor (String) async throws -> Data

struct ReviewDetail: View {
    let session: ReviewSession
    let summary: ReviewSummary
    @Bindable var navigation: ReviewNavigation
    @State private var discussion: DiscussionReader
    private var model: ReviewDetailModel {
        discussion.model
    }

    init(
        session: ReviewSession,
        summary: ReviewSummary,
        navigation: ReviewNavigation,
        reader: DiscussionReader? = nil,
    ) {
        self.session = session
        self.summary = summary
        self.navigation = navigation
        _discussion = State(initialValue: reader ?? DiscussionReader(
            session: session,
            reviewID: summary.id,
            model: ReviewDetailModel(),
            association: navigation.association,
        ))
    }

    @Environment(\.openingReview) private var openingReview
    @Environment(\.windowLocation) private var location
    @State private var resumeIntent: UUID?
    @State private var resumeAfterRefresh: ReviewResume?

    private struct Load: Hashable {
        let selection: UUID?
        let refresh: UUID
        let history: String?
        let draft: String
        let issue: String?
    }

    var body: some View {
        @Bindable var model = model
        Group {
            if !openingReview, let display = model.displayed {
                reading(display)
                    .modifier(ProgressControls.plan(
                        session: session,
                        display: display,
                        discussion: discussion,
                        id: summary.id,
                        association: discussion.association,
                        resume: resumeIntent,
                        latest: { request in
                            resumeAfterRefresh = request
                            model.choose(nil, refreshDraft: true)
                        },
                    ))
                    .modifier(ShowingReview(
                        generation: session.generation,
                        awaitingTarget: { [discussion] in
                            discussion.pendingLink != nil && discussion.loadError == nil
                        },
                        hideDiscussion: { [discussion] in
                            guard discussion.presented else { return nil }
                            discussion.presented = false
                            return { discussion.presented = true }
                        },
                        read: { [discussion] in display.windowLink(discussion) },
                    ))
                    .id(ObjectIdentifier(display))
                    .toolbar {
                        RevisionToolbar(
                            model: model,
                            display: display,
                            reviewID: summary.id,
                            association: discussion.association,
                        )
                    }
                    .safeAreaInset(edge: .top) { status(display) }
                    .modifier(ReviewToastHost(
                        session: session,
                        context: .plan,
                        source: display.progressSource(
                            summary.id,
                            association: discussion.association,
                        ),
                    ))
                    .onChange(of: session.connection.isOffline) { _, offline in
                        if !offline, case .current = session.connection {
                            model.retryOfflineHistory()
                        }
                    }
            } else if !openingReview, let issue = model.problem {
                ContentUnavailableView {
                    Label("Couldn’t open plan", systemSymbol: .exclamationmarkTriangle)
                } description: {
                    Text(summary.issue ?? issue)
                    if let warning = summary.historyIssue ?? model.historyProblem {
                        Text(warning)
                    }
                } actions: {
                    Button("Retry Requested Version", action: retry)
                    Button("Open Latest Draft") { model.choose(nil, refreshDraft: true) }
                    if !model.timeline.revisions.isEmpty {
                        Menu("Open a Verified Version") {
                            ForEach(model.timeline.revisions) { revision in
                                Button(revision.title + " · " + String(revision.id.prefix(8))) {
                                    model.choose(revision.id)
                                }
                            }
                        }
                    }
                }
                .onAppear { location?.pending = nil }
            } else {
                ProgressView("Opening plan")
            }
        }
        .modifier(DiscussionMargin(reader: discussion))
        .sheet(isPresented: $model.versionsOpen) {
            if let display = model.displayed {
                RevisionList(model: model, display: display)
            }
        }
        .onChange(of: navigation.request, initial: true) { _, request in
            // Back can mount the same detail again. Keep the current revision,
            // section and composer instead of replaying its original link.
            guard model.requested == nil || model.received != request else { return }
            model.received = request
            model.versionsOpen = false
            let link = request?.target
            model.requested = .init(revision: link?.revision, base: link?.from, link: link)
        }
        .reviewRead(id: Load(
            selection: model.requested?.nonce,
            refresh: model.retryID,
            history: summary.historyDigest,
            draft: summary.digest,
            issue: summary.historyIssue,
        )) {
            let selection = model.pending
            let link = selection?.link
            if selection?
                .refreshDraft == true ||
                (link != nil && link?.digest == nil && link?.revision == nil)
            {
                await session.refresh()
            }
            guard !Task.isCancelled else { return }
            // The live draft can render immediately. A named comparison needs
            // the history graph first to validate its revision and parent.
            let refresh: @MainActor @Sendable () async -> Void = {
                await model.refreshHistory(incomplete: summary.historyIssue != nil) {
                    try await session.history(summary.id)
                }
            }
            async let history: Void = refresh()
            if selection == nil || selection?.revision != nil || selection?.base != nil {
                await history
            }
            // A new history digest updates the picker without replacing an
            // already pinned comparison or its scroll and focus state.
            guard !Task.isCancelled, let selection,
                  model.pending?.nonce == selection.nonce else { return }
            await model.load(selection) { revision, allowOlder in
                if revision == nil, let digest = selection.link?.digest {
                    return try await session.linkedDraft(summary.id, digest: digest)
                }
                return try await session.read(
                    summary.id,
                    allowOlderCopy: allowOlder,
                    revision: revision,
                )
            }
            if !Task.isCancelled, model.problem == nil {
                if let request = resumeAfterRefresh, !request.cancelled {
                    resumeIntent = request.id
                } else {
                    resumeIntent = navigation.resumeOnOpen
                }
                navigation.resumeOnOpen = nil
                resumeAfterRefresh = nil
                discussion.changedVersion()
                if let link = selection.link, let item = DiscussionItem(link: link) {
                    discussion.pendingLink = item
                }
                if navigation.openOutbox {
                    navigation.openOutbox = false
                    discussion.browse(.drafts)
                }
                if let target = navigation.inboxPlan {
                    navigation.inboxPlan = nil
                    discussion.openInbox(target)
                }
                model.draftAtSelection = summary.digest
            }
            await history
        }
    }

    private func retry() {
        Task {
            await session.refresh()
            model.retry()
        }
    }

    @ViewBuilder private func reading(_ display: DisplayedReview) -> some View {
        if display.showingChanges, let before = display.before, let earlier = display.earlier {
            ReviewComparisonView(
                before: before,
                display: display,
                loadBefore: loader(before, revision: earlier),
                loadAfter: loader(display.reader.content, revision: display.revision),
            )
            .modifier(PlanNavigator(reader: display.reader, comparison: display))
            .navigationTitle("Changes")
            .navigationBarTitleDisplayMode(.inline)
        } else {
            ReaderView(
                reader: display.reader,
                loadFigure: loader(display.reader.content, revision: display.revision),
            )
        }
    }

    private func loader(_ content: ReviewContent, revision: ReviewRevision?) -> FigureLoader {
        { asset in
            try await session.image(
                reviewID: summary.id,
                digest: content.digest,
                assetID: asset,
                revision: revision?.id,
            )
        }
    }

    private func status(_ display: DisplayedReview) -> some View {
        VStack {
            if let association = discussion.association {
                Text(verbatim: association.reviewLabel).font(ReviewFont.footnote)
            }
            if case .interrupted = session.connection, !session.connection.isOffline {
                ConnectionStatus(session: session).font(ReviewFont.footnote)
            }
            if let warning = summary.historyIssue {
                Label(warning, systemSymbol: .exclamationmarkTriangle).font(ReviewFont.footnote)
            }
            let history = session.connection.isOffline && model.historyOffline ? nil : model
                .historyProblem
            if let issue = model.problem ?? history ?? summary.issue {
                Text(issue).font(ReviewFont.footnote)
                Button("Retry", action: retry)
            }
            if (display.revision == nil ? display.reader.content.digest : model.draftAtSelection) !=
                summary.digest
            {
                Button("Draft changed · Open Latest Draft") { model.choose(nil, refreshDraft: true)
                }
            }
            if !model.timeline.revisions.isEmpty || display.revision != nil {
                RevisionLabel(model: model, display: display).disabled(model.loading)
                if let id = display.revision?.id, model.timeline.index(id) == nil,
                   model.historyProblem == nil
                {
                    Text(
                        "This version is absent from the refreshed history. You are reading the copy opened in this window.",
                    )
                    .font(ReviewFont.footnote)
                }
            }
            if model.loading {
                ProgressView("Loading version")
            }
        }
        .frame(maxWidth: .infinity)
        .background(.background)
    }
}
