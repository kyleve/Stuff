import CryptoKit
import Foundation
import MrReviewAPI
import SwiftUI

struct ProtocolReview: View {
    let reader: PullReader
    let browser: PullViewerBrowser
    let item: PullViewerBrowser.Presentation
    let manifest: PullViewerManifest
    let graph: ProtocolGraph
    @State private var side = ProtocolSide.both
    @State private var source: PullViewerSource?
    @State private var playback: ProtocolPlayback?
    @State private var missing: String?
    @Environment(\.dismiss) private var dismiss

    private var selection: ViewerSelection? {
        if let playback, let state = playback.state {
            return ViewerSelection(
                target: item.target.id,
                recording: Self.recordingID(playback.revision, playback.run),
                state: state.number,
            )
        }
        return ViewerSelection(target: item.target.id, source: source?.id)
    }

    private static func recordingID(_ revision: String, _ run: ProtocolRun) -> String {
        SHA256
            .hash(data: Data([revision, run.config, run.logSHA256].joined(separator: "\u{0}").utf8))
            .map { String(format: "%02x", $0) }.joined()
    }

    private var traceSource: PullViewerSource? {
        playback?.source(in: manifest, graph: graph)
    }

    var body: some View {
        ScrollViewReader { proxy in
            List {
                Section {
                    ReviewProse(source: manifest.summary, collapsible: false)
                    ForEach(manifest.warnings, id: \.self) {
                        Text(verbatim: $0).font(ReviewFont.caption)
                    }
                    let playable = manifest.evidence
                        .flatMap { proof in proof.cases.filter { !$0.steps.isEmpty }.map { (
                            proof.revision,
                            $0,
                        ) } }
                    if !playable.isEmpty {
                        Menu("Watch a recorded run") {
                            ForEach(Array(playable.enumerated()), id: \.offset) { _, item in
                                Button(item.1.name + " · " + String(item.0.prefix(8))) { play(
                                    item.1,
                                    item.0,
                                ) }
                            }
                        }
                    }
                    if let missing {
                        Text(verbatim: missing)
                    }
                } header: { Text(verbatim: manifest.title) } footer: {
                    Text(verbatim: item.target.rule)
                }
                if let playback {
                    Section("Recorded execution") {
                        TraceControls(playback: playback)
                            .id("recording")
                        ProtocolCanvas(
                            graph: graph,
                            active: traceSource.flatMap { graph.nodeBySource[$0.id] },
                            side: side,
                            choose: choose,
                        )
                        if traceSource == nil, let line = playback.state?.generatedLine {
                            Text("Generated translation · line \(line)").font(ReviewFont.caption)
                        }
                        Button("Return to protocol comparison") {
                            playback.pause(); self.playback = nil; side = .both
                        }
                    }
                } else {
                    ProtocolFigure(
                        manifest: manifest,
                        graph: graph,
                        side: $side,
                        selected: $source,
                        active: nil,
                        choose: choose,
                    )
                }
                if let selected = traceSource ?? source {
                    Section("Selected source") {
                        ProtocolSourcePair(
                            source: selected,
                            manifest: manifest,
                            compare: side == .both && playback == nil,
                            reader: reader,
                            open: open,
                        )
                        .id("chosen-source")
                        if let id = selected.fileID, let index = reader.indices[id],
                           let lines = selected.lines,
                           let code = reader.code, let anchor = reader.codeAnchor(
                               reader.review.diff.files[index],
                               side: selected.side,
                               lines: lines,
                           ),
                           anchor.commit == selected.revision,
                           anchor.path.utf8.elementsEqual(selected.path.utf8),
                           anchor.quote.utf8.elementsEqual(selected.text.utf8)
                        {
                            Button("Ask privately") {
                                compose(source: selected) { code.open(.question(
                                    anchor,
                                    nil,
                                )) }
                            }
                            Button("Comment on GitHub · Private draft") {
                                compose(source: selected) { code.edit(anchor) }
                            }
                        }
                    }
                }
                if side.includes(.old), let old = manifest.old {
                    ProtocolSnapshotSection(
                        snapshot: old,
                        side: .old,
                        manifest: manifest,
                        choose: choose,
                        play: play,
                    )
                }
                if side.includes(.new), let new = manifest.new {
                    ProtocolSnapshotSection(
                        snapshot: new,
                        side: .new,
                        manifest: manifest,
                        choose: choose,
                        play: play,
                    )
                }
            }
            .onChange(of: source?.id) {
                _, id in if id != nil {
                    proxy.scrollTo(
                        "chosen-source",
                        anchor: .center,
                    )
                }
            }
            .onChange(of: playback.map(ObjectIdentifier.init)) {
                _, id in if id != nil {
                    proxy.scrollTo(
                        "recording",
                        anchor: .center,
                    )
                }
            }
        }
        .textSelection(.enabled)
        .toolbar {
            if !item.preview, let selection {
                ShareLink("Share visualization", item: reader.destination(viewer: selection).url)
            }
        }
        .onAppear {
            if playback == nil, source == nil {
                restore()
            }
        }
        .onChange(of: selection, initial: true) { _, value in browser.selected(value) }
    }

    private func compose(source: PullViewerSource, action: @escaping @MainActor () -> Void) {
        browser.composeAfterDismiss = action
        open(source)
    }

    private func open(_ src: PullViewerSource) {
        playback?.pause()
        browser.openSource = src
        dismiss()
    }

    private func choose(_ src: PullViewerSource) {
        playback?.pause()
        playback = nil
        source = src
        missing = nil
    }

    private func play(_ run: ProtocolRun, _ revision: String) {
        playback?.pause()
        playback = ProtocolPlayback(run: run, revision: revision)
        side = manifest.new?.revision == revision ? .new : .old
        source = nil
        missing = nil
    }

    private func restore() {
        guard let initial = item.initial else { return }
        if let id = initial.source {
            if let selected = manifest.sources.first(where: { $0.id == id }) {
                choose(selected)
            } else {
                missing = "The linked source is unavailable in this visualization."
            }
        } else if let recording = initial.recording, let state = initial.state {
            for proof in manifest.evidence {
                for run in proof.cases where Self.recordingID(proof.revision, run) == recording {
                    if let index = run.steps.firstIndex(where: { $0.number == state }) {
                        play(run, proof.revision)
                        playback?.move(to: index)
                        return
                    }
                }
            }
            missing = "The linked recording or state is unavailable for this comparison."
        }
    }
}
