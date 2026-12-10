import MrReviewAPI
import SwiftUI

struct ResolveThread: View {
    let thread: ReviewThread
    let confirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Text("The conversation stays in the plan. Reopen it to reply again.")
                if !thread.pending.isEmpty {
                    Section("Resolving cancels these requests") {
                        ForEach(thread.pending) { request in
                            Text(thread.events.first { $0.id == request.id }?.body ?? request.id)
                        }
                    }
                }
            }
            .navigationTitle("Resolve thread?")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Resolve", action: confirm) }
            }
        }
    }
}
