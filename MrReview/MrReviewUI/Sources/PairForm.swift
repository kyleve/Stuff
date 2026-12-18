import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI
import UIKit

enum PairDevice {
    case mac
    case phone
    case tablet

    @MainActor static var current: Self {
        #if targetEnvironment(macCatalyst)
            .mac
        #else
            UIDevice.current.userInterfaceIdiom == .pad ? .tablet : .phone
        #endif
    }

    var name: String {
        switch self {
            case .mac: "My Mac"
            case .phone: "My iPhone"
            case .tablet: "My iPad"
        }
    }

    var symbol: SFSymbol {
        switch self {
            case .mac: .laptopcomputer
            case .phone: .iphone
            case .tablet: .ipad
        }
    }
}

struct PairDraft {
    let kind: PairDevice
    var device: String
    var address: String
    var code: String

    init(_ kind: PairDevice, address: String = "", code: String = "") {
        self.kind = kind
        device = kind.name
        self.address = address
        self.code = code
    }

    var server: ReviewServer? {
        try? ReviewServer(address: address.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    var request: ReviewPairRequest {
        ReviewPairRequest(
            code: code.trimmingCharacters(in: .whitespacesAndNewlines),
            deviceName: device.trimmingCharacters(in: .whitespacesAndNewlines),
        )
    }
}

struct PairForm: View {
    let connection: ReviewSession.Connection
    let changingPairing: Bool
    let pendingLink: Bool
    @State var draft: PairDraft
    let help: () -> Void
    let pair: (ReviewServer, ReviewPairRequest) async throws -> Void
    @Environment(\.reviewStyle) private var style
    @State private var failure: (any Error)?

    var body: some View {
        VStack(alignment: .leading, spacing: style.launch.spacing) {
            PairIntroduction()
            if pendingLink {
                Text("Your review link will open after pairing.").font(ReviewFont.subheadline)
            }
            PairFields(draft: $draft).disabled(changingPairing)
            if let failure {
                Text(explanation(failure))
                Text(
                    "If pairing was interrupted, check the device list on your Mac before trying again. Pairing Help explains how.",
                )
                .font(ReviewFont.subheadline)
            } else if case let .interrupted(error) = connection {
                Text(explanation(error))
            }
            Text(
                "This device can read private drafts, post comments and resolve threads in all current and future reviews on this Mac.",
            )
            .font(ReviewFont.footnote).foregroundStyle(style.launch.secondary)
            PairActions(
                busy: changingPairing,
                ready: draft.server != nil && draft.request.isValid,
                submit: submit,
                help: help,
            )
        }
    }

    private func submit() {
        let request = draft.request
        guard !changingPairing, let server = draft.server, request.isValid else { return }
        draft.code = ""
        failure = nil
        // The shared session owns a submitted exchange even if its window closes.
        Task {
            do { try await pair(server, request) }
            catch { failure = error }
        }
    }
}

private struct PairIntroduction: View {
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.launch.gap) {
            Text("Pair with your Mac").font(style.reader.type.reviewTitle)
                .foregroundStyle(style.deck.ink)
                .accessibilityAddTraits(.isHeader)
            Text(
                "Run `./mr-review pair` on the Mac that hosts your reviews. Check the address against Terminal before entering the code.",
            )
            .foregroundStyle(style.launch.secondary)
            .textSelection(.enabled)
        }
    }
}

private struct PairActions: View {
    let busy: Bool
    let ready: Bool
    let submit: () -> Void
    let help: () -> Void

    var body: some View {
        VStack {
            Button(action: submit) {
                Text(busy ? "Connecting…" : "Pair as Owner")
                    .font(ReviewFont.headline)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .disabled(busy || !ready)
            Button("Where do I find the code?", action: help)
                .font(ReviewFont.subheadline)
                .frame(minHeight: 44)
        }
        .frame(maxWidth: .infinity)
    }
}
