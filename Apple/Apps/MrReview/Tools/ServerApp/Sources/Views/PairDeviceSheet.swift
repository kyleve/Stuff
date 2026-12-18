import AppKit
import SFSafeSymbols
import SwiftUI

struct PairDeviceSheet: View {
    let pairing: ServerPairing
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 14) {
            Image(systemSymbol: .iphone)
                .font(.largeTitle)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)
            Text("Pair a device").font(.title2.bold())
            Text(instructions)
            HStack {
                Text(pairing.address)
                    .fontWeight(.semibold)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
                CopyAddressButton(address: pairing.address)
                    .labelStyle(.iconOnly)
            }
            PairCode(pairing: pairing)
            Text("Pair only your own devices. They’ll have full access to this library.")
                .font(.callout)
                .foregroundStyle(.secondary)
            Button("Done") { dismiss() }
                .keyboardShortcut(.defaultAction)
                .controlSize(.large)
        }
        .multilineTextAlignment(.center)
        .padding(26)
        .frame(width: 410)
        .privacySensitive()
    }

    private var instructions: String {
        if pairing.address.hasPrefix("https://127.0.0.1:") {
            return "This address works only on this Mac. Enter it and the code in Mr Review."
        }
        return "Connect your device to Tailscale, then enter this address and code in Mr Review."
    }
}

private struct PairCode: View {
    let pairing: ServerPairing

    var body: some View {
        TimelineView(.explicit([Date.now, pairing.expires])) { context in
            if context.date < pairing.expires {
                Text("\(pairing.code.prefix(3)) \(pairing.code.suffix(3))")
                    .font(.system(.largeTitle, design: .monospaced, weight: .semibold))
                    .tracking(4)
                    .padding(.vertical, 8)
                    .frame(maxWidth: .infinity)
                    .background(.quaternary, in: .rect(cornerRadius: 12))
                    .accessibilityLabel(pairing.code.map(String.init).joined(separator: " "))
                Text("Expires at \(pairing.expires, format: .dateTime.hour().minute().second())")
                    .foregroundStyle(.secondary)
            } else {
                Text("This code has expired. Choose Pair Device to get another.")
            }
        }
    }
}

struct CopyAddressButton: View {
    let address: String
    @State private var copied = false
    @State private var failed = false

    var body: some View {
        Button(
            copied ? "Copied" : "Copy Address",
            systemSymbol: copied ? .checkmarkCircle : .documentOnDocument,
        ) {
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            copied = pasteboard.setString(address, forType: .string)
            failed = !copied
        }
        .help("Copy server address")
        .alert("Couldn’t copy the server address", isPresented: $failed) {
            Button("OK", role: .cancel) {}
        }
        .onChange(of: address) { copied = false }
    }
}
