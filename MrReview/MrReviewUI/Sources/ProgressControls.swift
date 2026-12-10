import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct ProgressControls: ViewModifier {
    let session: ReviewSession
    let source: ProgressReview
    let navigationID: UUID
    let summaryFile: String?
    let location: ProgressReview?
    let folded: (String) -> Int?
    let origin: DecisionOrigin
    let jump: (String, ProgressReview?) -> Void
    let resume: UUID?
    let latest: () -> Void
    @State private var model = ProgressUI()
    @State private var resumed: UUID?
    @Environment(\.scenePhase) private var scene
    @Environment(\.appearsActive) private var active

    @Environment(\.openURL) private var openURL

    private var snapshot: ProgressSnapshot? {
        session.savedProgress(model.snapshot?.review ?? source)
    }

    private var local: LocalProgress? {
        snapshot.map { LocalProgress(snapshot: $0, session: session) }
    }

    private var current: ProgressFile? {
        guard let id = location?.file else { return nil }
        return snapshot?.files.first { $0.id == id && !$0.withdrawn }
    }

    /// A short PR may fit entirely below its summary. Name the first file on the
    /// bar there without manufacturing a visit or a bookmark for its first line.
    private func decisionFile(in local: LocalProgress?) -> ProgressFile? {
        guard let id = location?.file ?? summaryFile, let file = local?.file(id),
              !file.withdrawn else { return nil }
        return file
    }

    private func bar(
        _ local: LocalProgress,
        _ file: ProgressFile?,
        _ decisions: ReviewDecisions,
    ) -> ReviewBarState {
        let scope = decisions.mark == nil ? nil : file.map {
            ReviewBarState.scope(page: source.page, folded: folded($0.id))
        }
        return ReviewBarState(
            path: location == nil ? file?.path : nil,
            summary: local.barSummary,
            details: local.counts,
            scope: scope,
            decisions: decisions,
            progress: { model.visible = true },
        )
    }

    private var pending: [ProgressWrite] {
        session.pendingProgress.filter { $0.target.review.sameReview(as: source) }
    }

    private var banner: String? {
        if let message = model.problem ?? model.notice {
            return message
        }
        if pending
            .contains(where: { session.progressIssues[$0.id] != nil })
        {
            return "A saved progress change needs attention"
        }
        if model.atEnd, let local, local.remaining.isEmpty {
            return local.counts + " · Check discussions before sign-off"
        }
        if case .interrupted = session
            .connection
        {
            return "Last known progress · Check connection and retry"
        }
        // A normal scroll sends a bookmark. Changing the viewport for every
        // in-flight position can itself move the reader and send another.
        if pending.contains(where: { write in
            switch write.action { case .opened, .bookmark: false; default: true }
        }) {
            return "Progress waiting to sync"
        }
        if local?
            .awaitingRefresh ==
            true
        {
            return "Decision accepted · Refresh progress for updated totals"
        }
        return nil
    }

    func body(content: Content) -> some View {
        @Bindable var model = model
        let local = local
        let commands = commands
        let decisionFile = decisionFile(in: local)
        let decisions = decisions(for: decisionFile, commands: commands)
        content
            .onChange(of: navigationID) { model.position.moved = true; model.cancelMovement() }
            .onChange(of: scene) { model.cancelMovement() }
            .onChange(of: active) {
                if !active {
                    model.cancelMovement()
                }
            }
            .onChange(of: model.visible) { model.cancelMovement() }
            .onChange(of: model.comparison?.target) { model.cancelMovement() }
            .onDisappear { model.cancelMovement() }
            .environment(\.reviewProgress, snapshot)
            .environment(\.localProgress, local)
            .environment(\.progressCommands, commands)
            .environment(\.reviewBar, local.map { bar($0, decisionFile, decisions) })
            .focusedSceneValue(\.reviewDecisions, decisions)
            .toolbar {
                Menu {
                    if let local {
                        Section(local.counts) {
                            if let decisionFile {
                                commands.actions(decisionFile)
                            }
                            if let undo = decisions
                                .undo
                            {
                                Button(undo.title, action: undo.perform)
                            }
                        }.disabled(model.writing)
                        Button("Resume review") { resumeLatest() }
                        Button("Next remaining") { decisions.next?.perform() }
                            .disabled(decisions.next == nil)
                    }
                    if let restore = model.returnToPlanChanges {
                        Button("Return to plan changes") {
                            model.returnToPlanChanges = nil
                            restore()
                        }
                    }
                    if let previous = model.previousComparison {
                        Button("Return to comparison for " + previous.file.path) {
                            model.returnToComparison()
                        }
                    }
                    Button("Progress and saved positions") { model.visible = true }
                } label: {
                    Label("Review progress", systemSymbol: .checkmarkCircle)
                }.accessibilityValue(local?.counts ?? "Unavailable")
            }
            .safeAreaInset(edge: .bottom) {
                if let file = model.preparing {
                    Button("Opening " + file.path + " · Cancel jump") { model.cancelMovement() }
                } else if let banner {
                    Button(banner) {
                        model.visible = true
                    }.font(.caption)
                }
            }
            .sheet(isPresented: $model.visible, onDismiss: { model.comparison = nil }) { panel }
            .confirmationDialog(
                "Wrap to the first remaining item?",
                isPresented: $model.wrapOnReader,
                presenting: model.wrap,
            ) { file in
                Button("Open " + file.path) { openIfRemaining(file) }
            }
            .task(id: Refresh(version: session.progressRefresh, intent: resume)) {
                // Even if the PR hash stayed put, another device may have
                // finished a file while this window was open. Wait for both
                // the latest review and its progress before choosing a target.
                await model.refresh(session, source: source)
                guard !Task.isCancelled, let intent = resume, resumed != intent else { return }
                resumed = intent
                guard model.problem == nil, let snapshot = model.snapshot else { return }
                if snapshot.current {
                    // Keep the summary above a completely untouched patch.
                    if !snapshot.isFresh || self.local?.hasDecisions == true {
                        resumeReview(snapshot)
                    }
                } else {
                    model.notice = "This version is no longer current. Refresh before resuming."
                }
            }
            .onChange(of: model.position.moved ? location : nil) { _, place in
                if let place,
                   scene == .active
                {
                    _ = model.position.observe(place, session: session)
                }
            }
            .task(id: Visit(
                target: current?.target,
                location: location,
                active: canVisit,
                moved: model.position.moved,
            )) {
                guard !Task.isCancelled, canVisit, let file = current, let location else { return }
                let move = model.position.moved ? model.position.observe(
                    location,
                    session: session,
                ) : nil
                if let expected = model.awaitingFile, expected != file.id {
                    // Let a programmatic jump settle before recording the row
                    // SwiftUI briefly exposes at the old scroll position.
                    do { try await Task.sleep(for: .milliseconds(600)) } catch { return }
                }
                model.awaitingFile = nil
                model.visit(session, file: file)
                guard let move, model.position.shouldSave(location) else { return }
                do {
                    try await Task.sleep(for: .milliseconds(500))
                    try Task.checkCancellation()
                    try await save(location, file: file, move: move)
                } catch {
                    if !Task.isCancelled {
                        model.notice = explanation(error)
                    }
                }
            }
    }

    private func save(_ place: ProgressReview, file: ProgressFile, move: UUID) async throws {
        guard model.position.shouldSave(place) else { return }
        try await session.bookmark(place, target: file.target, move: move)
        if model.position.observed?.move == move {
            model.position.saved = place
        }
    }

    private func resumeLatest() {
        Task {
            // A quick tap can beat the scroll debounce. Persist the move before
            // a plan reload destroys this reader and asks for the last position.
            if canVisit, let location, let current, model.position.moved {
                let move = model.position.observe(location, session: session)
                do { try await save(location, file: current, move: move) }
                catch { model.notice = explanation(error); return }
            }
            latest()
        }
    }

    private var canVisit: Bool {
        scene == .active && !model.visible && (resume == nil || resume == resumed) && snapshot?
            .current == true
    }

    private struct Refresh: Hashable {
        let version: UUID
        let intent: UUID?
    }

    private struct Visit: Hashable {
        let target: ProgressTarget?
        let location: ProgressReview?
        let active: Bool
        let moved: Bool
    }

    private var commands: ProgressCommands {
        .init(
            session: session,
            model: model,
            page: source.page,
            folded: folded,
            local: local,
            decide: decide,
            showComparison: showComparison,
        )
    }

    private func decisions(
        for decisionFile: ProgressFile?,
        commands: ProgressCommands,
    ) -> ReviewDecisions {
        let item = model.comparison ?? decisionFile
        let unlocked = !model.writing && !model.visible
        var undo: ReviewDecisionCommand?
        if unlocked, let target = snapshot?.undo, local?.hasDecisions == false {
            undo = .init(title: "Undo last decision") { decide(target, .undo) }
        }
        var next: ReviewDecisionCommand?
        if unlocked, let destination = local?.next(after: current?.id) {
            next = .init(title: "Next remaining") { advance(destination.file, destination.wrap) }
        }
        return .init(
            mark: unlocked ? item.flatMap(commands.mark) : nil,
            skip: unlocked ? item.flatMap(commands.skip) : nil,
            next: next,
            undo: undo,
        )
    }

    private func decide(_ target: ProgressTarget, _ action: ProgressAction) {
        model.mark(
            session,
            write: .init(target: target, action: action),
            origin: origin,
            advance: advance,
        )
    }

    private func openInWindow(_ url: URL) {
        model.visible = false
        openURL(url)
    }

    private func findCurrent(_ write: ProgressWrite) {
        guard case let .pull(pin) = write.target.review else {
            openInWindow(write.target.currentReviewURL)
            return
        }
        let epoch = session.generation
        let position = origin.position()
        Task {
            do {
                let latest = try await session.currentComparison(pin.id)
                guard latest.registration == pin.registration
                else { throw ReviewClientError.changed }
                let rows = try await session.progress(.pull(latest))
                guard model.visible, model.comparison == nil, session.generation == epoch,
                      position == origin.position() else { return }
                guard let file = rows.locate(
                          write.target,
                          previousPath: session.decisionPaths[write.id],
                      ),
                      !file.withdrawn
                else {
                    model.notice = "This path moved, disappeared or has more than one match. Open the current review to find it."
                    return
                }
                openInWindow(PullDestination(
                    id: latest.id,
                    registration: latest.registration,
                    comparison: latest.comparison,
                    fileID: file.id,
                    side: nil,
                    lines: nil,
                ).url)
            } catch { model.notice = explanation(error) }
        }
    }

    private var panel: some View {
        @Bindable var model = model
        return NavigationStack {
            List {
                if let issue = model.problem {
                    Text(verbatim: issue)
                }
                if let notice = model.notice {
                    Text(verbatim: notice)
                    Button("Dismiss notice") { model.notice = nil }
                }
                ForEach(pending) { write in
                    if let issue = session.progressIssues[write.id] {
                        Text(issue + " · " +
                            (session.decisionPaths[write.id] ?? local?.file(write.target.fileID)?
                                .path ?? write.target.fileID))
                        if write.isDecision {
                            if let file = snapshot?.locate(
                                write.target,
                                previousPath: session.decisionPaths[write.id],
                            ) {
                                Button("Inspect " + file.path) { open(file) }
                            }
                            Button("Find in current review") { findCurrent(write) }
                            Button("Open current review") {
                                openInWindow(write.target.currentReviewURL)
                            }
                        }
                        Button("Retry") {
                            Task {
                                do { try await session.retryProgress(write.id) }
                                catch { model.notice = explanation(error) }
                            }
                        }
                        Text(
                            "Forgetting this local action cannot reverse a change already saved on the mini.",
                        )
                        Button("Forget local action") {
                            Task {
                                do { try await session.dismissProgressIssue(write.id) }
                                catch { model.notice = explanation(error) }
                            }
                        }
                    } else {
                        Text(
                            "Waiting for the mini · \(session.decisionPaths[write.id] ?? local?.file(write.target.fileID)?.path ?? write.target.fileID)",
                        )
                    }
                }
                Button("Refresh progress") { Task { await model.refresh(session, source: source) } }
                if let snapshot, let local {
                    Section(local.counts) {
                        if local.remaining.isEmpty {
                            Text(local.hasDecisions
                                ? "Waiting for confirmation or updated totals. Discussion and sign-off are separate."
                                : "Nothing left to read. Discussion and sign-off are separate.")
                        }
                        Toggle("Remaining only", isOn: $model.remainingOnly)
                        ForEach(model.remainingOnly ? local.remaining : snapshot.files) { file in
                            DisclosureGroup(file
                                .path + " · " + (local.status(file.id) ?? file.statusLabel))
                            {
                                Button(file
                                    .preferComparison ? "Open changes since review" : "Open")
                                {
                                    open(file)
                                }
                                commands.actions(file)
                            }.buttonStyle(.borderless)
                        }
                    }
                    Text(
                        "The mini keeps comparisons needed for review. Unreferenced comparisons expire after 30 days.",
                    )
                    .font(.footnote)
                    Section("Last positions") {
                        if let earlier = model.startingBookmark,
                           !snapshot.bookmarks.contains(earlier)
                        {
                            Button("Original position when this review opened") {
                                openInWindow(earlier.location.url)
                            }
                        }
                        ForEach(snapshot.bookmarks) { bookmark in
                            if let id = bookmark.restoredFileID {
                                Button(bookmark.deviceName + " · " + bookmark.saved.formatted()) {
                                    model.visible = false
                                    move(id, bookmark.location)
                                }
                            } else {
                                Text(bookmark
                                    .deviceName +
                                    " · This file changed. Its earlier position cannot be restored here.")
                                Button("Open original position") {
                                    openInWindow(bookmark.location.url)
                                }
                            }
                        }
                    }
                }
            }
            .onScrollPhaseChange { _, phase in
                if phase == .interacting {
                    model.cancelMovement()
                }
            }
            .navigationDestination(item: $model.comparison) { file in
                if let reading = model.displayedComparison, reading.file.target == file.target {
                    ProgressChanges(
                        session: session,
                        reading: reading,
                        open: {
                            model.comparison = nil
                            model.visible = false
                            move(file.id, nil)
                        },
                        actions: {
                            if let fresh = snapshot?.files
                                .first(where: { $0.target == file.target })
                            {
                                commands.actions(fresh)
                            } else {
                                Text(
                                    "This item changed. Return to progress to inspect its latest state.",
                                )
                            }
                        },
                    )
                    .id(file.target)
                    .onScrollPhaseChange { _, phase in
                        if phase == .interacting {
                            model.cancelMovement()
                        }
                    }
                    .task(id: file.target) {
                        if scene == .active {
                            model.visit(session, file: file)
                        }
                    }
                }
            }
            .navigationTitle("Review progress")
            .toolbar { Button("Done") { model.visible = false } }
        }
        .safeAreaInset(edge: .bottom) {
            if let file = model.preparing {
                Button("Opening " + file.path + " · Cancel jump") { model.cancelMovement() }
            }
        }
        .confirmationDialog(
            "Wrap to the first remaining item?",
            isPresented: $model.wrapInPanel,
            presenting: model.wrap,
        ) { file in
            Button("Open " + file.path) { openIfRemaining(file) }
        }
    }

    private func resumeReview(_ snapshot: ProgressSnapshot) {
        model.remainingOnly = true
        let bookmark = snapshot.resumeBookmark(
            pending: session.pendingProgress,
            issues: session.progressIssues,
        )
        if let bookmark, bookmark.restoredFileID == nil {
            model.notice = "The file at your last position changed. Its earlier link is under Last positions."
        }
        if let local, local.hasDecisions {
            guard let first = local.remaining.first else { model.visible = true; return }
            if let bookmark,
               bookmark.restoredFileID == first.id
            {
                move(first.id, bookmark.location)
            } else {
                open(first)
            }
            return
        }
        switch snapshot.resume(from: bookmark) {
            case let .place(id, location): move(id, location)
            case let .remaining(file): open(file)
            case .finished: model.visible = true
        }
    }

    private func move(_ id: String, _ place: ProgressReview?) {
        if let restore = origin.capturePlanComparison?() {
            model.returnToPlanChanges = restore
        }
        model.awaitingFile = current?.id == id ? nil : id
        jump(id, place)
    }

    private func advance(_ file: ProgressFile, _ wrap: Bool) {
        if wrap {
            model.wrap = file
        } else {
            openIfRemaining(file)
        }
    }

    private func openIfRemaining(_ file: ProgressFile) {
        guard let fresh = local?.remaining.first(where: { $0.target == file.target }) else {
            model.notice = "The next item changed. Check Review progress."
            return
        }
        model.rememberComparison()
        open(fresh)
    }

    private func showComparison(_ file: ProgressFile) {
        model.showComparison(file)
    }

    private func open(_ file: ProgressFile) {
        if file.preferComparison || file.withdrawn {
            showComparison(file)
        } else {
            model.visible = false
            move(file.id, nil)
        }
    }
}

struct ReadingScroll: ViewModifier {
    @Environment(\.progressCommands) private var commands

    func body(content: Content) -> some View {
        content.onScrollPhaseChange { _, phase in
            if phase == .interacting {
                commands?.model.cancelMovement()
                commands?.model.position.moved = true
            }
        }
    }
}

extension EnvironmentValues {
    @Entry var progressCommands: ProgressCommands?
}

@MainActor struct ProgressCommands {
    let session: ReviewSession
    let model: ProgressUI
    let page: Bool
    let folded: (String) -> Int?
    let local: LocalProgress?
    let decide: (ProgressTarget, ProgressAction) -> Void
    let showComparison: (ProgressFile) -> Void

    private func enabled(_ file: ProgressFile) -> Bool {
        file.editable && file.state == .remaining && file.issue == nil && !model.writing &&
            local?.waiting(file.id) == false
    }

    func mark(_ file: ProgressFile) -> ReviewDecisionCommand? {
        guard enabled(file) else { return nil }
        return .init(title: file.decisionTitle(page: page, folded: folded(file.id))) {
            decide(file.target, file.withdrawn ? .acknowledge : .review)
        }
    }

    func skip(_ file: ProgressFile) -> ReviewDecisionCommand? {
        guard !file.withdrawn, enabled(file) else { return nil }
        return .init(title: file.skipTitle(page: page, folded: folded(file.id))) { decide(
            file.target,
            .skip,
        ) }
    }

    @ViewBuilder func actions(_ file: ProgressFile) -> some View {
        if let issue = file.issue {
            Text(verbatim: issue)
        }
        if let reason = file.reason {
            Text(verbatim: reason)
        }
        if local?.waiting(file.id) == true {
            Text(local?.status(file.id) ?? "Waiting for the mini")
        } else if file.editable {
            if file.state == .remaining {
                let mark = mark(file)
                Button(file.decisionTitle(page: page, folded: folded(file.id))) { mark?.perform() }
                    .disabled(mark == nil)
                if !file.withdrawn {
                    let skip = skip(file)
                    Button(file.skipTitle(page: page, folded: folded(file.id))) { skip?.perform() }
                        .disabled(skip == nil)
                }
            } else {
                Button("Mark unreviewed") { decide(file.target, .reset) }
                    .disabled(model.writing)
            }
        } else {
            Text("Historical view · Open the latest version to decide")
        }
        if file.canCompare, model.comparison == nil {
            Button("Compare with my last decision") { showComparison(file) }
        }
    }
}

extension ProgressTarget {
    fileprivate var currentReviewURL: URL {
        switch review {
            case let .pull(destination): destination.id.appURL
            case let .plan(destination):
                ReviewDestination(
                    reviewID: destination.reviewID,
                    pageID: fileID,
                    association: destination.association,
                ).url
        }
    }
}
