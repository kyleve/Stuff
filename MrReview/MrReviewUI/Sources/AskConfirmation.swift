import MrReviewAPI
import SwiftUI

struct AskConfirmation: View {
    let question: String
    let agent: ReviewAgent
    let started: Bool
    let authorize: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Your question") { Text(verbatim: question) }
                CodexAccess(agent: agent)
                if started {
                    Text(
                        "Moving the question stops the batch reply. Check edits already underway before publishing.",
                    )
                }
                Button("Ask Codex", action: authorize)
            }
            .navigationTitle("Ask now?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }
}

private struct CodexAccess: View {
    let agent: ReviewAgent

    var body: some View {
        Section("One read-only reply") {
            if agent.forksConversation {
                Text(
                    "Codex will work in a copy of the linked planning conversation. The original conversation can continue separately.",
                )
            } else {
                Text("Codex will start a fresh conversation without the earlier planning chat.")
            }
            Text(
                "Codex receives the passage and recent messages. It can search and read text files tracked by Git, including edits saved in this checkout. Your configured Codex provider may receive this context.",
            )
            Text(
                "The answer will appear here. Codex cannot edit files, publish changes or resolve this thread.",
            )
        }
    }
}
