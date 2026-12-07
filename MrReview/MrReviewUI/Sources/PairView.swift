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
                        "Start the service with ./mr-review serve. Pairing is read-only by default. For owner access, run ./mr-review pair --plan SERIES --write. Paste the private pairing record below.",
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
    let session: ReviewSession
    let inspect: (() -> Void)?
    let forget: () async throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                ForEach(session.reviews) { review in
                    let box = session.outbox(review.id)
                    if !box.drafts.isEmpty || !box.pending.isEmpty {
                        Section(review.title) {
                            Text("\(box.drafts.count) drafts · \(box.pending.count) pending sends")
                            Text(
                                "Return to Drafts to copy or sync anything you want to keep. Forgetting this Mac or resetting the device erases local copies, including unsent work.",
                            )
                        }
                    }
                }
                Button("Forget Mac…", role: .destructive) { confirming = true }
                    .confirmationDialog(
                        "Remove pairing, cached reviews, private drafts and pending sends from this device?",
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
