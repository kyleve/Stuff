import MrReviewAPI
import MrReviewCore
import SwiftUI

/// Only this view follows individual lines. Reading the position in the parent
/// would rebuild the toolbar, file navigator and decision commands on every scroll.
struct ProgressVisits: View {
    let session: ReviewSession
    let model: ProgressUI
    let current: ProgressFile?
    let active: Bool
    let location: @MainActor () -> ProgressReview?
    @Environment(\.scenePhase) private var scene

    private struct Visit: Hashable {
        let target: ProgressTarget?
        let location: ProgressReview?
        let active: Bool
        let moved: Bool
    }

    var body: some View {
        let location = active ? location() : nil
        Color.clear.frame(width: 0, height: 0)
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
                active: active,
                moved: model.position.moved,
            )) {
                guard !Task.isCancelled, active, let file = current, let location,
                      location.file == file.id else { return }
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
                    try await model.save(session, location, file: file, move: move)
                } catch {
                    if !Task.isCancelled {
                        model.notice = explanation(error)
                    }
                }
            }
    }
}

extension ProgressUI {
    func save(
        _ session: ReviewSession,
        _ place: ProgressReview,
        file: ProgressFile,
        move: UUID,
    ) async throws {
        guard position.shouldSave(place) else { return }
        try await session.bookmark(place, target: file.target, move: move)
        if position.observed?.move == move {
            position.saved = place
        }
    }
}
