import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI
import UIKit

struct PairView: View {
    let connection: ReviewSession.Connection
    let changingPairing: Bool
    let inspect: (() -> Void)?
    let pendingLink: Bool
    var initial = PairDraft(.current)
    let pair: (ReviewServer, ReviewPairRequest) async throws -> Void
    @State private var help = false
    @State private var about = false
    #if !targetEnvironment(macCatalyst)
        @State private var updates = false
    #endif

    var body: some View {
        NavigationStack {
            PairPage {
                PairForm(
                    connection: connection,
                    changingPairing: changingPairing,
                    pendingLink: pendingLink,
                    draft: initial,
                    help: { help = true },
                    pair: pair,
                )
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Pairing Help") { help = true }
                        #if targetEnvironment(macCatalyst)
                            ReviewUpdateButton()
                        #else
                            Button("App Updates") { updates = true }
                        #endif
                        Button("About Mr Review") { about = true }
                    } label: { Label("More options", systemSymbol: .ellipsis) }
                }
            }
            #if !targetEnvironment(macCatalyst)
            .navigationDestination(isPresented: $updates) { ReviewUpdatePage() }
            #endif
            .navigationDestination(isPresented: $about) { ReviewAbout() }
            .sheet(isPresented: $help) { PairHelp(inspect: inspect) }
        }
    }
}

#if DEBUG
    import SnapshotKit

    public enum PairSnapshots: SnapshotProviding {
        public static var snapshots: [SnapshotCase] {
            SnapshotCase(
                name: "Pair",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ) + SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    colorSchemes: [.dark],
                    dynamicTypes: [.accessibility3],
                    layoutTraits: [.phonePortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                PairView(
                    connection: .unpaired,
                    changingPairing: false,
                    inspect: nil,
                    pendingLink: true,
                    initial: PairDraft(.phone),
                    pair: { _, _ in },
                ).reviewRoot()
            }
            SnapshotCase(
                name: "TitlePage",
                configurations: SnapshotConfiguration.combinations(devices: [
                    .viewport(
                        name: "wide",
                        size: CGSize(width: 920, height: 680),
                        layoutTraits: .init(
                            horizontalSizeClass: .regular,
                            verticalSizeClass: .regular,
                            interfaceIdiom: .pad,
                        ),
                    ),
                ]),
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                PairView(
                    connection: .unpaired,
                    changingPairing: false,
                    inspect: nil,
                    pendingLink: false,
                    initial: PairDraft(.tablet, address: "mini.example.ts.net", code: "001234"),
                    pair: { _, _ in },
                ).reviewRoot()
            }
        }
    }

    #Preview("Pair a device") { PairSnapshots.snapshotPreviews }
#endif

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
                TextField("Mr Review or GitHub PR link", text: $text, axis: .vertical)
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
                            navigation.follow(url)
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
    @State private var queuedCode = [CodeDraft]()
    @State private var problem: String?

    var body: some View {
        NavigationStack {
            Form {
                NavigationLink("About Mr Review") { ReviewAbout() }
                if let endpoint = session.endpoint {
                    Section("Full owner access") {
                        Text(verbatim: endpoint.absoluteString).textSelection(.enabled)
                        ConnectionStatus(session: session, showUpdate: false)
                        Text(
                            "Forgetting this Mac removes local data. To revoke this device, run `./mr-review devices` and `./mr-review revoke ID` on the Mac.",
                        )
                    }
                }
                ForEach(session.reviews) { review in
                    let box = session.outbox(review.id)
                    if !box.drafts.isEmpty || !box.pending.isEmpty {
                        Section(review.title) {
                            Text("\(box.drafts.count) drafts · \(box.pending.count) pending sends")
                            Text(
                                "Copy or sync anything you want to keep. A reset retires pending actions. Forgetting this Mac also removes all local copies.",
                            )
                            SavedReviewText(box: box)
                        }
                    }
                }
                if !session.recoveredText.isEmpty {
                    Section("Recovered text") {
                        Text(
                            "These private copies survived a reset or a change in access. Check the original discussion before sending again. Nothing here will be resent automatically.",
                        )
                        ForEach(
                            session.recoveredText.keys.sorted { $0.uuidString < $1.uuidString },
                            id: \.self,
                        ) { id in
                            if let value = session.recoveredText[id] {
                                RecoveredCopy(value: value, canDiscard: !session.recovering) {
                                    do { try await session.discardRecoveredText(id) }
                                    catch { problem = explanation(error) }
                                }
                            }
                        }
                    }
                }
                if !queuedCode.isEmpty {
                    Section("Unsent GitHub drafts") {
                        DisclosureGroup("Saved text") {
                            ForEach(queuedCode, id: \.version) { draft in
                                if session.pullRegistrations?
                                    .contains(draft.anchor.target.registration) == true
                                {
                                    Text(verbatim: draft.anchor.label)
                                }
                                Text(verbatim: draft.publicationBody).textSelection(.enabled)
                            }
                        }
                    }
                }
                Button("Forget Mac…", role: .destructive) { confirming = true }
                    .disabled(session.changingPairing)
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
                RecoveryActions(inspect: inspect, context: .connection)
            }
            .task(id: session.pullRefresh) {
                do { queuedCode = try await session.unsentCodeText() }
                catch {
                    if !Task.isCancelled {
                        problem = explanation(error)
                    }
                }
            }
            .navigationTitle("Connection")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

private struct RecoveredCopy: View {
    let value: String
    let canDiscard: Bool
    let discard: () async -> Void
    @State private var confirming = false

    var body: some View {
        DisclosureGroup("Unsent text") {
            Text(verbatim: value).textSelection(.enabled)
            Button("Copy text") { UIPasteboard.general.string = value }
            Button("Discard…", role: .destructive) { confirming = true }
                .disabled(!canDiscard)
                .confirmationDialog(
                    "Discard this local copy?",
                    isPresented: $confirming,
                    titleVisibility: .visible,
                ) {
                    Button("Discard text", role: .destructive) { Task { await discard() } }
                }
        }.buttonStyle(.borderless)
    }
}

/// The plan itself can be missing from the cache while its queue survives.
/// Keep a way to rescue unsent text without opening the reader or contacting the Mac.
private struct SavedReviewText: View {
    let box: ReviewOutbox

    var body: some View {
        DisclosureGroup("Saved text") {
            ForEach(box.drafts, id: \.versionID) { draft in
                Text(verbatim: text(draft)).textSelection(.enabled)
            }
            ForEach(box.pending) { send in
                Text(verbatim: send.action.title + "\n" + send.action.body).textSelection(.enabled)
            }
        }
    }

    private func text(_ draft: ReviewDraft) -> String {
        do {
            let form = try JSONDecoder().decode(DiscussionDraft.self, from: draft.payload)
            return [form.title, form.destination, form.body, form.source, form.reason]
                .filter { !$0.isEmpty }.joined(separator: "\n")
        } catch {
            return String(decoding: draft.payload, as: UTF8.self)
        }
    }
}
