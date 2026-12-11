import MrReviewAPI
import MrReviewCore
import SwiftUI

struct ProgressViewerControls: View {
    let session: ReviewSession
    let file: ProgressFile
    @State private var options: ProgressViewerOptions?
    @State private var issue: String?

    var body: some View {
        VStack(alignment: .leading) {
            if let options {
                ForEach(options.choices) { choice in
                    DisclosureGroup {
                        ForEach([PullSide.new, .old], id: \.self) { side in
                            NavigationLink(side == .new ? "Compare head revisions" :
                                "Compare base revisions")
                            {
                                PersonalProtocolView(
                                    session: session,
                                    file: file.target,
                                    choice: choice,
                                    side: side,
                                )
                            }
                        }
                    } label: {
                        VStack(alignment: .leading) {
                            Text(verbatim: "Visualize " + choice.target.path)
                            Text(verbatim: choice.before + " · " + choice.examplePath)
                                .font(ReviewFont.caption)
                        }
                    }
                }
                if let gap = options.issue {
                    Text(verbatim: gap).font(ReviewFont.caption)
                }
            } else if let issue {
                Text(verbatim: issue).font(ReviewFont.caption)
            }
        }
        .task(id: Refresh(
            target: file.target,
            rules: session.ruleRefresh,
            progress: session.progressRefresh,
        )) {
            options = nil
            issue = nil
            do {
                let values = try await session.personalViewers(file.target)
                try Task.checkCancellation()
                options = values
            } catch {
                if !Task.isCancelled {
                    issue = "Visualization unavailable. " + explanation(error)
                }
            }
        }
    }
}

/// Every source in this view belongs to a personal comparison. The reader can
/// inspect the recorded range here, then open the ordinary PR to comment.
private struct PersonalProtocolView: View {
    let session: ReviewSession
    let file: ProgressTarget
    let choice: ProgressViewerChoice
    let side: PullSide
    @State private var rendered: Rendered?
    @State private var selectedSide = ProtocolSide.both
    @State private var selectedSource: PullViewerSource?
    @State private var playback: ProtocolPlayback?
    @State private var issue: String?
    @State private var fallback: PullViewerManifest?
    @State private var attempt = UUID()

    private struct Rendered {
        let manifest: PullViewerManifest
        let graph: ProtocolGraph
    }

    var body: some View {
        List {
            Section(side == .new ? "Head revisions since review" : "Base revisions since review") {
                Text(verbatim: "Marked · " + choice.before)
                Text(verbatim: "Current · " + choice.after)
                Text(verbatim: choice.examplePath).font(ReviewFont.caption)
                if choice.target.kind == .folder {
                    Text("\(choice.files) reviewed files use this baseline.")
                        .font(ReviewFont.caption)
                }
            }
            if let rendered {
                let model = rendered.manifest
                ProtocolFigure(
                    manifest: model,
                    graph: rendered.graph,
                    side: $selectedSide,
                    selected: $selectedSource,
                    active: active(in: rendered),
                    choose: choose,
                )
                if let source = selectedSource {
                    Section("Pinned source") {
                        ProtocolSourceLink(
                            source: source,
                            reader: nil,
                            repository: repository,
                            open: { _ in },
                        )
                    }
                }
                if let playback {
                    Section("Recorded execution") { TraceControls(playback: playback) }
                }
                if selectedSide.includes(.old), let old = model.old {
                    snapshot(old, .old, model)
                }
                if selectedSide.includes(.new), let new = model.new {
                    snapshot(new, .new, model)
                }
                ForEach(model.warnings, id: \.self) { Text(verbatim: $0) }
            } else if let fallback {
                ViewerFallback(
                    manifest: fallback,
                    reader: nil,
                    repository: repository,
                    open: { _ in },
                )
            } else if let issue {
                Text(verbatim: issue)
                Button("Retry") { attempt = UUID() }
            } else {
                ProgressView("Opening recorded comparison")
            }
        }
        .textSelection(.enabled)
        .navigationTitle("Since my last decision")
        .task(id: Refresh(
            target: file,
            rules: session.ruleRefresh,
            progress: session.progressRefresh,
            attempt: attempt,
        )) {
            playback?.pause()
            playback = nil
            selectedSource = nil
            rendered = nil
            fallback = nil
            issue = nil
            do {
                let value = try await session.personalViewer(file, choice: choice, side: side)
                guard value.format == 1, value.viewer == "tla" else {
                    fallback = value
                    return
                }
                let graph = try await Task
                    .detached(priority: .userInitiated) { try ProtocolGraph(value) }.value
                try Task.checkCancellation()
                rendered = Rendered(manifest: value, graph: graph)
            } catch {
                if !Task.isCancelled {
                    issue = explanation(error)
                }
            }
        }
        .onDisappear { playback?.pause() }
    }

    private var repository: String? {
        if case let .pull(pin) = file.review {
            return pin.id.repository
        }
        return nil
    }

    private func choose(_ source: PullViewerSource) {
        playback?.pause()
        playback = nil
        selectedSource = source
    }

    private func active(in result: Rendered) -> String? {
        guard let source = playback?.source(in: result.manifest, graph: result.graph)
        else { return nil }
        return result.graph.nodeBySource[source.id]
    }

    private func snapshot(
        _ snapshot: PullProtocolSnapshot,
        _ side: PullSide,
        _ manifest: PullViewerManifest,
    ) -> some View {
        ProtocolSnapshotSection(
            snapshot: snapshot,
            side: side,
            manifest: manifest,
            choose: choose,
        ) { run, revision in
            playback?.pause()
            playback = ProtocolPlayback(run: run, revision: revision)
            selectedSource = nil
        }
    }
}

private struct Refresh: Equatable {
    let target: ProgressTarget
    let rules: UUID
    let progress: UUID
    var attempt: UUID?
}
