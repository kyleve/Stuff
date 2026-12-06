import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

@MainActor @Observable
final class ReviewNavigation {
    struct Request: Equatable {
        let target: ReviewDestination
        let nonce = UUID()
    }

    var selection: String?
    var column = NavigationSplitViewColumn.sidebar
    var request: Request?
    var message: String?
    var pasting = false
    var settings = false

    func open(_ url: URL) {
        guard let target = ReviewDestination(url: url),
              target.thread == nil
        else {
            message = "This build can open plan pages, sections and version comparisons. Check the review link."
            return
        }
        request = Request(target: target)
        selection = target.reviewID
        column = .detail
        pasting = false
        settings = false
    }
}

struct LibraryWindow: View {
    let session: ReviewSession
    @Bindable var navigation: ReviewNavigation
    let inspect: (() -> Void)?
    let forget: () async throws -> Void
    @State private var query = ""

    private var reviews: [ReviewSummary] {
        session.reviews
            .filter {
                query.isEmpty || "\($0.title) \($0.series)".localizedCaseInsensitiveContains(query)
            }
    }

    var body: some View {
        Group {
            if session.paired {
                library
            } else {
                PairView(session: session, inspect: inspect, pendingLink: navigation.request != nil)
            }
        }
        .alert(
            "Review link",
            isPresented: Binding(
                get: { navigation.message != nil },
                set: {
                    if !$0 {
                        navigation.message = nil
                    }
                },
            ),
        ) {
            Button("OK") {}
        } message: { Text(navigation.message ?? "") }
        .sheet(isPresented: $navigation.pasting) { PasteReviewLink(navigation: navigation) }
        .sheet(isPresented: $navigation.settings) {
            ConnectionSettings(inspect: inspect, forget: forget)
        }
    }

    private var library: some View {
        NavigationSplitView(preferredCompactColumn: $navigation.column) {
            List(selection: $navigation.selection) {
                ConnectionStatus(session: session)
                ForEach(reviews) { review in
                    NavigationLink(value: review.id) {
                        VStack(alignment: .leading) {
                            Text(review.title).font(.headline)
                            Text(review.series).font(.caption).foregroundStyle(.secondary)
                            if let issue = review.issue {
                                Label(issue, systemSymbol: .exclamationmarkTriangle).font(.caption)
                            }
                            if let issue = review.historyIssue {
                                Label(issue, systemSymbol: .exclamationmarkTriangle).font(.caption)
                            }
                        }
                    }
                }
                if reviews.isEmpty {
                    Text(query
                        .isEmpty ? "No plans are shared with this device." : "No matching plans.")
                }
            }
            .navigationTitle("Plans")
            .searchable(text: $query, prompt: "Find a plan")
            .refreshable { await session.refresh() }
            .toolbar {
                Button("Open Review Link", systemSymbol: .link) { navigation.pasting = true }
                    .keyboardShortcut("o")
                Button("Refresh", systemSymbol: .arrowClockwise) { Task { await session.refresh() }
                }
                .keyboardShortcut("r")
                Button("Connection", systemSymbol: .gearshape) { navigation.settings = true }
            }
        } detail: {
            NavigationStack {
                if let id = navigation.selection {
                    if let review = session.reviews.first(where: { $0.id == id }) {
                        ReviewDetail(session: session, summary: review, navigation: navigation)
                            .id(id)
                    } else {
                        ContentUnavailableView(
                            "Plan unavailable",
                            systemSymbol: .document,
                            description: Text(
                                "Refresh the library or check the pairing and access on your Mac.",
                            ),
                        )
                    }
                } else {
                    ContentUnavailableView("Choose a plan", systemSymbol: .document)
                }
            }
        }
        .onChange(of: navigation.selection) { _, id in
            if navigation.request?.target.reviewID != id {
                navigation.request = nil
            }
        }
    }
}

struct ConnectionStatus: View {
    let session: ReviewSession

    var body: some View {
        VStack(alignment: .leading) {
            switch session.connection {
                case .unpaired: EmptyView()
                case .checking: Text("Checking for updates…")
                case .current: Text("Connected")
                case let .interrupted(error):
                    Label("Showing saved data", systemSymbol: .exclamationmarkTriangle)
                    Text(explanation(error))
            }
            if let date = session.checked {
                Text("Last synced \(date.formatted(date: .abbreviated, time: .shortened))")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.footnote)
        .accessibilityElement(children: .combine)
    }
}
