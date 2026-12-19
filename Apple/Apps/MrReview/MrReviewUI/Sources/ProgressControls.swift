import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct ProgressControls: ViewModifier {
    let session: ReviewSession
    let source: ProgressReview
    let navigationID: UUID
    let summaryFile: String?
    let currentID: String?
    let location: @MainActor () -> ProgressReview?
    let folded: (String) -> Int?
    let origin: DecisionOrigin
    let jump: (String, ProgressReview?) -> Void
    let resume: UUID?
    let latest: (ReviewResume) -> Void
    @State private var model = ProgressUI()
    @State private var resumed: UUID?
    @State private var undoToastID: UUID?
    @AppStorage("review.markAsIScroll") private var markAsIScroll = true
    @Environment(\.scenePhase) private var scene
    @Environment(\.reviewActive) private var reviewActive
    @Environment(\.isEnabled) private var enabled
    @Environment(\.appearsActive) private var active

    @Environment(\.reviewToasts) private var toasts
    @Environment(\.offlineToast) private var offline
    @Environment(\.openURL) private var openURL

    private var snapshot: ProgressSnapshot? {
        // Only a plan may resolve its live draft to a different digest. A
        // refreshed PR can have identical file IDs under a new comparison.
        session.savedProgress(source.page ? model.snapshot?.review ?? source : source)
    }

    private var local: LocalProgress? {
        model.index.read(snapshot, session: session)
    }

    private var current: ProgressFile? {
        guard let currentID, let file = local?.file(currentID), !file.withdrawn else { return nil }
        return file
    }

    /// A short PR may fit entirely below its summary. Name the first file on the
    /// bar there without manufacturing a visit or a bookmark for its first line.
    private func decisionFile(in local: LocalProgress?) -> ProgressFile? {
        guard let id = currentID ?? summaryFile, let file = local?.file(id),
              !file.withdrawn else { return nil }
        return file
    }

    private func bar(
        _ local: LocalProgress,
        _ file: ProgressFile?,
        _ decisions: ReviewDecisions,
    ) -> ReviewBarState {
        let scope = decisions.mark == nil ? nil : file.flatMap { file -> String? in
            let count = folded(file.id)
            guard count != 0 else { return nil }
            return ReviewBarState.scope(page: source.page, folded: count)
        }
        return ReviewBarState(
            path: currentID == nil ? file?.path : nil,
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
        if let error = model.problem {
            if !ReviewSession.isOffline(error) {
                return explanation(error)
            }
            if offline == nil {
                return "Progress unavailable offline"
            }
        }
        if let message = model.notice {
            return message
        }
        if pending
            .contains(where: { session.progressIssues[$0.id] != nil })
        {
            return "A saved progress change needs attention"
        }
        if offline != nil || session.connection.isOffline {
            return nil
        }
        if model.atEnd, let local, local.remaining.isEmpty {
            return local.counts + " · Check discussions before sign-off"
        }
        if case .interrupted = session.connection {
            return "Last known progress · Check connection and retry"
        }
        // Keep the viewport stable while scrolling. The progress strip shows
        // pending automatic marks and the banner still reports any failures.
        if pending.contains(where: { $0.isDecision && !model.reviewedByScrolling($0) }) {
            return "Progress waiting to sync"
        }
        if let local, session.acceptedProgress.contains(where: {
            local.file($0.target.fileID)?.target == $0.target && !model.reviewedByScrolling($0)
        }) {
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
            .onChange(of: reviewActive && enabled) { _, visible in
                if !visible {
                    model.cancelMovement()
                }
            }
            .onChange(of: active) {
                if !active {
                    model.cancelMovement()
                }
            }
            .onChange(of: model.visible) { model.cancelMovement() }
            .onChange(of: model.comparison?.target) { model.cancelMovement() }
            .onChange(of: confirmationStatus) { _, status in
                dismissUndo()
                present(status)
            }
            .onDisappear {
                model.cancelMovement()
                model.confirmation = nil
                dismissUndo()
            }
            .environment(\.localProgress, local)
            .environment(\.progressCommands, commands)
            .environment(\.scrollReview, scrollReview(local))
            .environment(\.reviewBar, local.map { bar($0, decisionFile, decisions) })
            .reviewSceneValue(\.reviewDecisions, decisions)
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
                    if !source.page {
                        Toggle("Mark files reviewed as I scroll", isOn: $markAsIScroll)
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
                    }.font(ReviewFont.caption)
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
            .onChange(of: session.pullRefresh) { _, refresh in
                model.recovery.synchronized(refresh)
            }
            .reviewRead(id: Refresh(
                version: session.progressRefresh,
                retry: model.recovery.retry,
                intent: resume,
                source: source,
            )) {
                // Even if the PR hash stayed put, another device may have
                // finished a file while this window was open. Wait for both
                // the latest review and its progress before choosing a target.
                model.beginResume(resume)
                await model.refresh(session, source: source)
                guard !Task.isCancelled, let intent = resume, resumed != intent else { return }
                resumed = intent
                guard model.consumeResume(intent), model.problem == nil,
                      let snapshot = model.snapshot else { return }
                if snapshot.current {
                    // Keep the summary above a completely untouched patch.
                    if !snapshot.isFresh || self.local?.hasDecisions == true {
                        resumeReview(snapshot)
                    }
                } else {
                    model.notice = "This version is no longer current. Refresh before resuming."
                }
            }
            .background {
                ProgressVisits(
                    session: session,
                    model: model,
                    current: current,
                    active: canVisit,
                    location: location,
                )
            }
    }

    private var confirmationStatus: DecisionConfirmation.Status {
        guard let confirmation = model.confirmation else { return .waiting }
        if let undoToastID, toasts?.current?.id != undoToastID {
            return .dismiss
        }
        guard case .current = session.connection, offline == nil, scene == .active, active,
              reviewActive, enabled, !model.visible, model.scrollSaves.isEmpty,
              model.problem == nil, session.progressIssues[confirmation.write.id] == nil,
              let snapshot, let local else { return .dismiss }
        if model.writing || session.pendingProgress.contains(confirmation.write) ||
            session.acceptedProgress.contains(confirmation.write)
        {
            return .waiting
        }
        return confirmation.status(
            receipt: session.latestDecisionReceipt,
            snapshot: snapshot,
            local: local,
        )
    }

    private func dismissUndo() {
        if let undoToastID {
            toasts?.dismiss(undoToastID)
            self.undoToastID = nil
        }
    }

    private func present(_ status: DecisionConfirmation.Status) {
        guard let confirmation = model.confirmation else { return }
        guard let toasts else {
            model.confirmation = nil
            return
        }
        switch status {
            case .waiting: break
            case .dismiss: model.confirmation = nil
            case .show(_, nil):
                model.confirmation = nil
                toasts.show(confirmation.message)
            case let .show(id, target?):
                model.confirmation?.offered = target
                toasts.show(confirmation.message, action: "Undo") {
                    [weak model, weak session, origin] in
                    guard let model, let session, case .current = session.connection,
                          let current = model.confirmation, current.write.id == id,
                          current.offered == target, !model.writing, !model.visible,
                          model.scrollSaves.isEmpty,
                          let snapshot = session.savedProgress(target.review),
                          current.status(
                              receipt: session.latestDecisionReceipt,
                              snapshot: snapshot,
                              local: LocalProgress(snapshot: snapshot, session: session),
                          ) == .show(id, target) else { return }
                    model.mark(
                        session,
                        write: .init(target: target, action: .undo),
                        origin: origin,
                    ) { _, _ in }
                }
                undoToastID = toasts.current?.id
        }
    }

    private func resumeLatest() {
        let request = model.requestResume()
        Task {
            guard !request.cancelled else { return }
            // A quick tap can beat the scroll debounce. Persist the move before
            // a plan reload destroys this reader and asks for the last position.
            if canVisit, let location = location(), let current, location.file == current.id,
               model.position.moved
            {
                let move = model.position.observe(location, session: session)
                do { try await model.save(session, location, file: current, move: move) }
                catch { model.notice = explanation(error); return }
            }
            guard !request.cancelled else { return }
            latest(request)
        }
    }

    private var canVisit: Bool {
        (source.page || model.snapshot?.review == source) &&
            reviewActive && enabled && scene == .active && !model
            .visible && (resume == nil || resume == resumed) && snapshot?
            .current == true
    }

    private func scrollReview(_ local: LocalProgress?) -> ScrollReview? {
        guard !source.page, markAsIScroll, active, canVisit, model.canReviewScroll,
              snapshot?.review == source, let local else { return nil }
        let generation = session.generation
        return ScrollReview(target: local.scrollTarget) { target in
            guard target.review == source else { return }
            model.reviewScrolledFile(
                session,
                target: target,
                generation: generation,
                origin: origin,
            )
        }
    }

    private struct Refresh: Hashable {
        let version: UUID
        let retry: UUID?
        let intent: UUID?
        let source: ProgressReview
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
        if unlocked, model.scrollSaves.isEmpty, let target = snapshot?.undo,
           local?.hasDecisions == false
        {
            undo = .init(title: "Undo last decision") { decide(target, .undo) }
        }
        var next: ReviewDecisionCommand?
        if unlocked, let destination = local?.next(
            after: current?.id,
            deferring: origin.deferredFiles(),
        ) {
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
                    Text(verbatim: explanation(issue))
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
                    .font(ReviewFont.footnote)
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
                        if reviewActive, enabled, scene == .active {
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
            guard let first = local.next(after: nil, deferring: origin.deferredFiles())?.file
            else { model.visible = true; return }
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
            case let .remaining(file):
                open(local?.next(after: nil, deferring: origin.deferredFiles())?.file ?? file)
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
    @Entry var scrollReview: ScrollReview?
}

@MainActor struct ScrollReview {
    let target: (String) -> ProgressTarget?
    let save: (ProgressTarget) -> Void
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
            !model.scrollSaves.contains(file.target) && local?.waiting(file.id) == false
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
