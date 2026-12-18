import SwiftUI

extension View {
    /// A parked review stays mounted to preserve the reader and its editors.
    /// Pause presentation reads without cancelling a draft save or a decision.
    func reviewRead(
        id: some Equatable,
        priority: TaskPriority = .userInitiated,
        _ action: @escaping @MainActor () async -> Void,
    ) -> some View {
        modifier(ReviewRead(id: id, priority: priority, action: action))
    }
}

private struct ReviewRead<ID: Equatable>: ViewModifier {
    let id: ID
    let priority: TaskPriority
    let action: @MainActor () async -> Void
    @Environment(\.reviewActive) private var active
    @State private var completed: ID?

    func body(content: Content) -> some View {
        content
            .task(id: active ? id : nil, priority: priority) {
                // A switch back to unchanged content can use the previous read.
                // If the previous task was cancelled, start the latest request.
                guard active, !Task.isCancelled, completed != .some(id) else { return }
                completed = nil
                await action()
                if !Task.isCancelled {
                    completed = id
                }
            }
            .onDisappear { completed = nil }
    }
}
