import SwiftUI

struct PairHelp: View {
    let inspect: (() -> Void)?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Get a code") {
                    Text(
                        "Open Terminal on the Mac that hosts your reviews. Run the pairing command from the repository folder.",
                    )
                    Text(verbatim: "./mr-review pair").font(ReviewFont.body.monospaced())
                        .textSelection(.enabled)
                    Text(
                        "If you installed the command in your home folder, run `~/.local/bin/mr-review pair` instead.",
                    )
                }
                Section("Connect this device") {
                    Text(
                        "For a Tailscale address, connect both devices to Tailscale and copy the full name from Terminal.",
                    )
                    Text(
                        "For a local connection on the same Mac, run the command with `--local` and copy the entire address, including the certificate fingerprint.",
                    )
                    Text(
                        "Check the address, give this device a recognizable name and paste the six digits. If five minutes have passed, request a new code.",
                    )
                }
                Section("If pairing was interrupted") {
                    Text(
                        "Use the same command on the Mac with `devices` in place of `pair`. Revoke any unused entry before requesting another code.",
                    )
                }
                Section("App and recovery") {
                    RecoveryActions(inspect: inspect, context: .unpaired)
                }
            }
            .navigationTitle("Pairing Help")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
