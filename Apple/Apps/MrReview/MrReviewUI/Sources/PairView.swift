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
    @Environment(\.reviewIcons) private var icons
    @State private var choosingIcon = false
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
                        if let icons, icons.supported {
                            Button(icons.title) { choosingIcon = true }
                        }
                        Button("About Mr Review") { about = true }
                    } label: { Label("More options", systemSymbol: .ellipsis) }
                }
            }
            #if !targetEnvironment(macCatalyst)
            .navigationDestination(isPresented: $updates) { ReviewUpdatePage() }
            #endif
            .navigationDestination(isPresented: $choosingIcon) {
                if let icons {
                    ReviewIconPicker(model: icons)
                }
            }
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
    let shelf: ReviewShelf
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
                            shelf.follow(url)
                        }
                    }.disabled(url == nil)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
