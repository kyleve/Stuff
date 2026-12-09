import MrReviewAPI
import SwiftUI

/// Freeze the recipient, question and action together. A refresh while the
/// sheet is open must never redirect permission to another Codex session.
struct AskButton: View {
    let title: String
    let question: String
    let permission: AnswerAuthorization?
    var started = false
    let authorize: (AnswerAuthorization) -> Void
    @State private var confirmation: Confirmation?

    private struct Confirmation: Identifiable {
        let id = UUID()
        let question: String
        let permission: AnswerAuthorization
        let started: Bool
        let authorize: (AnswerAuthorization) -> Void
    }

    var body: some View {
        Button(title + "…") {
            guard let permission else { return }
            confirmation = Confirmation(
                question: question,
                permission: permission,
                started: started,
                authorize: authorize,
            )
        }
        .disabled(permission == nil)
        .sheet(item: $confirmation) { captured in
            AskConfirmation(
                question: captured.question,
                agent: captured.permission.agent,
                started: captured.started,
            ) {
                confirmation = nil
                captured.authorize(captured.permission)
            }
        }
    }
}
