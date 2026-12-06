import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

typealias FigureLoader = @MainActor (String) async throws -> Data

struct ReviewDetail: View {
    let session: ReviewSession
    let summary: ReviewSummary
    @Bindable var navigation: ReviewNavigation
    @State private var reader: ReaderState?
    @State private var problem: String?
    @State private var retry = UUID()
    @State private var loading = false

    private struct Load: Hashable {
        let request: UUID?
        let retry: UUID
    }

    var body: some View {
        Group {
            if let reader {
                ReaderView(reader: reader) { asset in
                    try await session.image(
                        reviewID: summary.id,
                        digest: reader.content.digest,
                        assetID: asset,
                    )
                }
                .safeAreaInset(edge: .top) {
                    VStack {
                        if case .interrupted = session
                            .connection
                        {
                            ConnectionStatus(session: session)
                        }
                        if let problem {
                            Text(problem).font(.footnote)
                        }
                        if reader.content.digest != summary.digest || problem != nil {
                            Button("Open Latest Draft") { retry = UUID() }.disabled(loading)
                        }
                    }.background(.background)
                }
            } else if let issue = summary.issue ?? problem {
                ContentUnavailableView {
                    Label("Couldn’t open plan", systemSymbol: .exclamationmarkTriangle)
                } description: { Text(issue) } actions: {
                    Button("Try Again") { retry = UUID() }
                }
            } else {
                ProgressView("Opening plan")
            }
        }
        .task(id: Load(request: navigation.request?.nonce, retry: retry)) { await load() }
    }

    private func load() async {
        let target = navigation.request?.nonce != consumed ? navigation.request?.target : nil
        loading = true
        defer {
            if !Task.isCancelled {
                loading = false
            }
        }
        do {
            let content = try await session.read(summary.id, allowOlderCopy: reader == nil)
            try Task.checkCancellation()
            guard let first = content.pages.first else { throw ReviewClientError.invalidResponse }
            let next = ReaderState(content: content, page: first)
            if reader?.focusOnly == true {
                next.toggleFocus()
            }
            if let target {
                next.open(page: target.pageID, section: target.section)
                if let digest = target.digest, digest != content.digest {
                    problem = "The draft differs from the linked version."
                } else {
                    problem = nil
                }
                // Keep the request identity stable for this task. A later manual
                // adoption restores the passage the user is actually reading.
                consumed = navigation.request?.nonce
            } else {
                problem = nil
                if let previous = reader {
                    next.restore(previous)
                }
            }
            reader = next
        } catch {
            guard !Task.isCancelled else { return }
            problem = explanation(error)
        }
    }

    @State private var consumed: UUID?
}
