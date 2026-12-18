import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct ProtocolViewer: View {
    let reader: PullReader
    let browser: PullViewerBrowser
    let item: PullViewerBrowser.Presentation
    @Environment(\.dismiss) private var dismiss
    @State private var load: Load = .waiting
    let refresh: UUID?
    @State private var attempt = UUID()
    @State private var restore: ViewerSelection?

    private struct Request: Equatable {
        let attempt: UUID
        let refresh: UUID?
    }

    enum Load {
        case waiting
        case unavailable(String)
        case unsupported(PullViewerManifest)
        case ready(PullViewerManifest, ProtocolGraph)
    }

    var body: some View {
        NavigationStack {
            Group {
                switch load {
                    case .waiting: ProgressView("Opening protocol view")
                    case let .unavailable(reason):
                        ContentUnavailableView {
                            Label("Visualization unavailable", systemSymbol: .docText)
                        } description: { Text(verbatim: reason) } actions: {
                            Button("Retry") { attempt = UUID() }
                        }
                    case let .unsupported(manifest):
                        List {
                            ViewerFallback(manifest: manifest, reader: reader) { source in
                                browser.openSource = source
                                dismiss()
                            }
                        }
                    case let .ready(manifest, graph):
                        ProtocolReview(
                            reader: reader,
                            browser: browser,
                            item: .init(
                                target: item.target,
                                preview: item.preview,
                                initial: restore,
                            ),
                            manifest: manifest,
                            graph: graph,
                        )
                }
            }
            .navigationTitle(item.preview ? "Proposed visualization" : SidebarFileNames
                .name(item.target.path))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Back to diff") { dismiss() }
                }
            }
            .task(id: Request(attempt: attempt, refresh: refresh)) { await read() }
        }
    }

    private func read() async {
        restore = browser.selection ?? item.initial
        load = .waiting
        do {
            let manifest = try await browser.service.manifest(item.target.id, item.preview)
            try Task.checkCancellation()
            guard manifest.comparison == reader.review.diff.id,
                  manifest.target.id == item.target.id
            else {
                throw ViewerError.changed
            }
            guard manifest.format == 1, manifest.viewer == "tla" else {
                load = .unsupported(manifest)
                return
            }
            let graph = try await Task
                .detached(priority: .userInitiated) { try ProtocolGraph(manifest) }.value
            try Task.checkCancellation()
            load = .ready(manifest, graph)
        } catch {
            if !Task.isCancelled {
                load = .unavailable(explanation(error))
            }
        }
    }
}

private enum ViewerError: LocalizedError {
    case changed
    var errorDescription: String? {
        "The visualization belongs to a different comparison. Open the current diff."
    }
}
