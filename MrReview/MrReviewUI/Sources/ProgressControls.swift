import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct ProgressControls: ViewModifier {
    let session: ReviewSession
    let source: ProgressReview
    let navigationID: UUID
    let location: ProgressReview?
    let folded: (String) -> Int?
    let jump: (String, ProgressReview?) -> Void
    let resume: UUID?
    let latest: () -> Void
    @State private var model = ProgressUI()
    @State private var resumed: UUID?
    @Environment(\.scenePhase) private var scene

    private var current: ProgressFile? {
        guard let id = location?.file else { return nil }
        return model.snapshot?.files.first { $0.id == id && !$0.withdrawn }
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
        return nil
    }

    func body(content: Content) -> some View {
        @Bindable var model = model
        content
            .onChange(of: navigationID) { model.position.moved = true }
            .environment(\.reviewProgress, model.snapshot)
            .environment(\.progressCommands, commands)
            .toolbar {
                Menu {
                    if let snapshot = model.snapshot {
                        Section(snapshot.counts) {
                            if let current {
                                commands.actions(current)
                            }
                            if let undo = snapshot.undo {
                                Button("Undo last decision") { model.mark(
                                    session,
                                    target: undo,
                                    action: .undo,
                                ) }
                            }
                        }.disabled(model.writing)
                        Button("Resume review") { resumeLatest() }
                        Button("Next remaining") { next(snapshot) }
                            .disabled(snapshot.remaining.isEmpty)
                    }
                    Button("Progress and saved positions") { model.visible = true }
                } label: {
                    Label("Review progress", systemSymbol: .checkmarkCircle)
                }.accessibilityValue(model.snapshot?.counts ?? "Unavailable")
            }
            .safeAreaInset(edge: .bottom) {
                if let banner {
                    Button(banner) {
                        model.visible = true
                    }.font(.caption)
                }
            }
            .sheet(isPresented: $model.visible, onDismiss: { model.comparison = nil }) { panel }
            .confirmationDialog("Wrap to the first remaining item?", isPresented: Binding(
                get: { model.wrap != nil },
                set: {
                    if !$0 {
                        model.wrap = nil
                    }
                },
            ), presenting: model.wrap) { file in
                Button("Open " + file.path) { open(file) }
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
                    if !snapshot.isFresh {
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
        scene == .active && !model.visible && (resume == nil || resume == resumed) && model
            .snapshot?.current == true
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
            showComparison: showComparison,
        )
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
                        Text(issue + " · " + write.target.fileID)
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
                        Text("Waiting for the mini · \(write.target.fileID)")
                    }
                }
                Button("Refresh progress") { Task { await model.refresh(session, source: source) } }
                if let snapshot = model.snapshot {
                    Section(snapshot.counts) {
                        if snapshot.remaining
                            .isEmpty
                        {
                            Text("No remaining files. Discussion and sign-off are separate.")
                        }
                        Toggle("Remaining only", isOn: $model.remainingOnly)
                        ForEach(model.remainingOnly ? snapshot.remaining : snapshot.files) { file in
                            DisclosureGroup(file.path + " · " + file.statusLabel) {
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
                            Link(
                                "Original position when this review opened",
                                destination: earlier.location.url,
                            )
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
                                Link("Open original position", destination: bookmark.location.url)
                            }
                        }
                    }
                }
            }
            .navigationDestination(item: $model.comparison) { file in
                ProgressChanges(session: session, file: file, open: {
                    model.comparison = nil
                    model.visible = false
                    move(file.id, nil)
                }, actions: {
                    if let fresh = model.snapshot?.files
                        .first(where: { $0.target == file.target })
                    {
                        commands.actions(fresh)
                    } else {
                        Text("This item changed. Return to progress to inspect its latest state.")
                    }
                })
                .task(id: file.target) {
                    if scene == .active {
                        model.visit(session, file: file)
                    }
                }
            }
            .navigationTitle("Review progress")
            .toolbar { Button("Done") { model.visible = false } }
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
        switch snapshot.resume(from: bookmark) {
            case let .place(id, location): move(id, location)
            case let .remaining(file): open(file)
            case .finished: model.visible = true
        }
    }

    private func move(_ id: String, _ place: ProgressReview?) {
        model.awaitingFile = current?.id == id ? nil : id
        jump(id, place)
    }

    private func next(_ snapshot: ProgressSnapshot) {
        guard let next = snapshot.next(after: current?.id) else { return }
        if next.wrap {
            model.wrap = next.file
        } else {
            open(next.file)
        }
    }

    private func showComparison(_ file: ProgressFile) {
        model.visible = true
        model.comparison = file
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
    let showComparison: (ProgressFile) -> Void

    @ViewBuilder func actions(_ file: ProgressFile) -> some View {
        if let issue = file.issue {
            Text(verbatim: issue)
        }
        if let reason = file.reason {
            Text(verbatim: reason)
        }
        if file.editable {
            if file.state == .remaining {
                Button(file.decisionTitle(page: page, folded: folded(file.id))) {
                    model.mark(
                        session,
                        target: file.target,
                        action: file.withdrawn ? .acknowledge : .review,
                    )
                }.disabled(file.issue != nil || model.writing)
                if !file.withdrawn {
                    Button(page ? "Skip page" : "Skip file") { model.mark(
                        session,
                        target: file.target,
                        action: .skip,
                    ) }
                    .disabled(file.issue != nil || model.writing)
                }
            } else {
                Button("Mark unreviewed") {
                    model.mark(session, target: file.target, action: .reset)
                }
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
