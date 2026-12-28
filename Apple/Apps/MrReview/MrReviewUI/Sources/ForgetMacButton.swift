import MrReviewCore
import OSLog
import SwiftUI

struct ForgetMacButton: View {
    let session: ReviewSession
    let forget: () async throws -> Void
    @State private var confirming = false
    @State private var problem: (any Error)?

    var body: some View {
        Button("Forget Mac…", role: .destructive) { confirming = true }
            .disabled(session.changingPairing)
            .settingsRow(.forget)
            .confirmationDialog(
                "Remove pairing, cached reviews, private drafts and pending sends from this device?",
                isPresented: $confirming,
                titleVisibility: .visible,
            ) {
                Button("Forget Mac", role: .destructive) {
                    Task {
                        do { try await forget() }
                        catch {
                            Logger(subsystem: "com.stuff.mrreview", category: "settings")
                                .error("Could not forget the paired Mac.")
                            problem = error
                        }
                    }
                }
            }
        if let problem {
            Text(explanation(problem))
        }
    }
}
