import MrReviewCore
import SwiftUI

struct RecoveryActions: View {
    var inspect: (() -> Void)?
    enum Context {
        case unpaired
        case connection
        case failedLaunch
    }

    var context: Context
    @State private var confirmingReset = false
    @State private var confirmingForget = false
    @State private var restart = false

    var body: some View {
        if context != .connection {
            ReviewUpdateButton()
        }
        if restart {
            Text("Quit Mr Review and reopen it to continue.")
        } else {
            if let inspect {
                Button("Inspect on Next Launch") {
                    inspect()
                    restart = true
                }
                .settingsRow(.inspect)
            }
            if context != .unpaired {
                Button("Reset Review Data…", role: .destructive) { confirmingReset = true }
                    .settingsRow(.reset)
                    .confirmationDialog(
                        "Reset review data on this device when you next open Mr Review?",
                        isPresented: $confirmingReset,
                        titleVisibility: .visible,
                    ) {
                        Button("Reset and Keep Pairing", role: .destructive) {
                            ReviewStorage.requestReset(discardText: context == .failedLaunch)
                            restart = true
                        }
                    } message: {
                        Text(context == .failedLaunch
                            ? "Copy or back up private work first. Even unreadable drafts, pending sends and cached reviews will be erased. Pairing stays in Keychain."
                            :
                            "Copy important work first. Pending actions stop and saved reviews and progress clear. Check Settings → Saved Text for any recovered copies. Pairing stays in Keychain.")
                    }
            }
            if context == .failedLaunch {
                Button("Forget Mac…", role: .destructive) { confirmingForget = true }
                    .confirmationDialog(
                        "Remove pairing and all local data on next launch, including unreadable drafts and pending sends? Back up private work first. Revoke access separately on the Mac.",
                        isPresented: $confirmingForget,
                        titleVisibility: .visible,
                    ) {
                        Button("Forget Mac", role: .destructive) {
                            ReviewStorage.requestForget()
                            restart = true
                        }
                    }
            }
        }
    }
}
