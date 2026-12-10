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
        case .invalidPairing: return "Check the pairing address and device name. If upgrading from 0011, preserve unsent work in the old app, then forget the old Mac and pair once."
        case .invalidCode: return "The Mac declined the code. Check the address and request a fresh code."
        case .rejected: return "The Mac revoked this device. Pair again with a new code."
        case .server(401): return "This service does not recognize the device. Restore the original checkout and service registration to resume. Copy unsent work before forgetting this Mac."
        case .server(403): return "The Mac refused this route. Check the server address and Tailscale setup."
        case .unavailable: return "This item is missing or no longer available."
        case .invalidResponse: return "The Mac returned an unreadable result."
        case .changed: return "The draft changed. Refresh to open its latest version."
        case .storageFormat: return "This app cannot open its review data. Copy private work with the previous app or back it up before resetting."
        case .replacedStore: return "Review storage changed. Refresh to reconnect. Check recovered text in Connection before sending anything again."
        case .superseded: return "The original review is no longer active."
        case let .differentBuild(build):
            let local = ReviewBuild.id
            let versions = "App API \(local). Mac service API \(build)."
            guard let here = ReviewBuild.number(local), let there = ReviewBuild.number(build),
                  here != there
            else {
                return versions + " Check the installed releases and retry. Saved work stays on this device."
            }
            return versions + (here < there
                ? " Update this app and retry. Saved work stays on this device."
                : " Finish updating the Mac service and retry. Saved work stays on this device.")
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
            RecoveryActions(inspect: inspect, context: .failedLaunch)
        }
    }
}
