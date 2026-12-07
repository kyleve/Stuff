import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

func explanation(_ error: any Error) -> String {
    guard let issue = error as? ReviewClientError else {
        if error is URLError {
            return "Check the Mac service and its address. For a remote Mac, check Tailscale on both devices."
        }
        return "The review could not be loaded. Check the connection and try again."
    }
    switch issue {
        case .invalidPairing: return "Check the address and device name from pairing. If you upgraded, reset local data and pair again."
        case .invalidCode: return "The Mac declined the code. Check the address and request a fresh code."
        case .rejected: return "The Mac revoked this device. Pair again with a new code."
        case .server(401): return "This service does not recognize the device. Restore the original checkout and service registration to resume. Copy unsent work before forgetting this Mac."
        case .server(403): return "The Mac refused this route. Check the server address and Tailscale setup."
        case .unavailable: return "This item is missing or no longer available."
        case .invalidResponse: return "The Mac returned an unreadable result."
        case .changed: return "The draft changed. Refresh to open its latest version."
        case .storageFormat: return "This cache belongs to an earlier build. Save any unsynced work in that build before choosing Reset Local Data and pairing again."
        case .superseded: return "The original review is no longer active."
        case let .differentBuild(build): return "This app is \(ReviewBuild.id). Install the matching app for Mac service \(build), or update the Mac."
        case let .keychain(status): return "The device could not access its pairing credential (\(status)). Unlock the device and check signing."
        case .server(422): return "This figure is unsupported or exceeds the preview limits."
        case let .server(status): return "The Mac returned status \(status). Try again after checking the service."
    }
}

struct LaunchFailure: View {
    let error: any Error
    let inspect: (() -> Void)?

    var body: some View {
        ContentUnavailableView {
            Label("Couldn’t open Mr Review", systemSymbol: .exclamationmarkTriangle)
        } description: {
            Text(explanation(error) + " Quit and reopen the app to try again.")
        } actions: {
            RecoveryActions(inspect: inspect)
        }
    }
}

struct RecoveryActions: View {
    var inspect: (() -> Void)?
    @State private var confirmingReset = false
    @State private var restart = false

    var body: some View {
        if restart {
            Text("Quit Mr Review and reopen it to continue.")
        } else {
            if let inspect {
                Button("Inspect on Next Launch") {
                    inspect()
                    restart = true
                }
            }
            Button("Reset Local Data…", role: .destructive) { confirmingReset = true }
                .confirmationDialog(
                    "Erase this device’s pairing, drafts, pending sends and cached reviews on next launch? Unsynced work will be lost. The checkout and other devices will remain intact.",
                    isPresented: $confirmingReset,
                    titleVisibility: .visible,
                ) {
                    Button("Reset on Next Launch", role: .destructive) {
                        ReviewStorage.requestReset()
                        restart = true
                    }
                }
        }
    }
}
