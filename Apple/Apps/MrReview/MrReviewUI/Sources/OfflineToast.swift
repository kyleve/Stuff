import SwiftUI

struct OfflineToast: View {
    enum Context {
        case library
        case emptyLibrary
        case plan
        case pull(saved: Date?, discussion: Bool)

        var compact: String {
            switch self {
                case .library: "Showing saved reviews"
                case .emptyLibrary: "Can’t reach the mini"
                case .plan, .pull: "Reading a saved copy"
            }
        }

        var message: String {
            switch self {
                case .emptyLibrary: compact
                case .library, .plan, .pull: "Can’t reach the mini. " + compact
            }
        }
    }

    let context: Context
    var pending = 0
    let retry: @MainActor () async -> Void
    @State private var details = false
    @State private var retrying = false

    var body: some View {
        ReviewNotice(
            message: retrying ? "Reconnecting…" : context.message,
            compact: retrying ? nil : context.compact,
            details: { details = true },
            action: .init(title: "Retry") { retrying = true },
            busy: retrying,
        )
        .sheet(isPresented: $details) {
            OfflineDetails(context: context, pending: pending) {
                details = false
                retrying = true
            }
            .presentationDetents([.medium, .large])
        }
        .task(id: retrying) {
            guard retrying else { return }
            await retry()
            retrying = false
        }
    }
}

private struct OfflineDetails: View {
    let context: OfflineToast.Context
    let pending: Int
    let retry: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    OfflineSummary(context: context)
                    if pending > 0 {
                        LabeledContent(
                            "Progress changes waiting to sync",
                            value: pending.formatted(),
                        )
                    }
                }
                DisclosureGroup("Connection help") {
                    Text(
                        "Check that Mr Review Server is running on the mini. If you connect over Tailscale, check that it’s connected on both devices.",
                    )
                }
                Button("Retry connection", action: retry)
            }
            .navigationTitle("Can’t reach the mini")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

private struct OfflineSummary: View {
    let context: OfflineToast.Context

    var body: some View {
        switch context {
            case .emptyLibrary:
                Text("Reconnect to load your reviews on this device.")
            case .library:
                Text("You’re seeing saved reviews. Newer changes may be missing.")
            case .plan:
                Text("You can keep reading this plan. Reconnect to see newer changes.")
            case let .pull(saved, discussion):
                Text("You can keep reading this comparison. Newer changes may be missing.")
                if let saved {
                    LabeledContent("Saved", value: saved.formatted())
                    Text("Plan links will be checked when you reconnect.")
                }
                LabeledContent(
                    "Discussion",
                    value: discussion ? "Saved copy" : "Unavailable offline",
                )
        }
    }
}

#if DEBUG
    #Preview("Offline review") {
        OfflineToast(context: .pull(saved: nil, discussion: true), retry: {}).reviewRoot()
    }
#endif
