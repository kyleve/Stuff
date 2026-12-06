import MrReviewCore
import SwiftUI

struct PairView: View {
    let session: ReviewSession
    let inspect: (() -> Void)?
    let pendingLink: Bool
    @Environment(\.reviewStyle) private var style
    @State private var record = ""
    @State private var failure: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: style.launch.spacing) {
                    Text("Connect to your Mac").font(.title2.bold())
                    Text(
                        "Start the service with ./mr-review serve. In a second terminal, run ./mr-review pair and paste its private JSON record below.",
                    )
                    .textSelection(.enabled)
                    if pendingLink {
                        Text("Your review link will open after pairing.")
                    }
                    SecureField("Pairing record", text: $record)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Button(session.changingPairing ? "Connecting…" : "Pair") {
                        Task {
                            do {
                                try await session.pair(record)
                                record = ""
                            } catch { failure = explanation(error) }
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(record.isEmpty || session.changingPairing)
                    if let failure {
                        Text(failure)
                    }
                    if case let .interrupted(error) = session
                        .connection
                    {
                        Text(explanation(error))
                    }
                    Divider()
                    RecoveryActions(inspect: inspect)
                }
                .padding(style.launch.inset)
                .frame(maxWidth: style.launch.width)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Mr Review")
        }
    }
}

struct PasteReviewLink: View {
    @Bindable var navigation: ReviewNavigation
    @State private var text = ""
    @Environment(\.dismiss) private var dismiss
    private var url: URL? {
        URL(string: text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("mrreview://plan/…", text: $text, axis: .vertical)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            .navigationTitle("Open Review Link")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Open") {
                        dismiss()
                        if let url {
                            navigation.open(url)
                        }
                    }.disabled(url == nil)
                }
            }
        }
        .presentationDetents([.medium])
    }
}

struct ConnectionSettings: View {
    let inspect: (() -> Void)?
    let forget: () async throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                Button("Forget Mac…", role: .destructive) { confirming = true }
                    .confirmationDialog(
                        "Remove the pairing and cached reviews from this device?",
                        isPresented: $confirming,
                        titleVisibility: .visible,
                    ) {
                        Button("Forget Mac", role: .destructive) {
                            Task {
                                do { try await forget(); dismiss() }
                                catch { problem = explanation(error) }
                            }
                        }
                    }
                if let problem {
                    Text(problem)
                }
                RecoveryActions(inspect: inspect)
            }
            .navigationTitle("Connection")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
