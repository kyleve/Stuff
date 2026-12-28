import Foundation
import MrReviewAPI
import MrReviewCore
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import WebKit

@MainActor struct ProtocolViewerTests {
    @Test func playingARecordingCanPauseResumeReplayAndStopAtMissingState() throws {
        let run = try Self.run([1, 2, 3, 5])
        let playback = ProtocolPlayback(run: run, revision: "fixture")
        playback.toggle()
        playback.advance()
        #expect(playback.state?.number == 2)
        playback.pause()
        playback.advance()
        #expect(playback.state?.number == 2)
        playback.toggle()
        playback.advance()
        playback.advance()
        #expect(playback.state?.number == 3)
        #expect(playback.issue != nil)
        #expect(!playback.playing)
        playback.move(to: 3)
        playback.toggle()
        #expect(playback.state?.number == 1)
        #expect(playback.playing)
        let complete = try ProtocolPlayback(run: Self.run([1, 2]), revision: "fixture")
        complete.toggle()
        complete.advance()
        #expect(complete.state?.number == 2)
        #expect(!complete.playing)
    }

    @Test(arguments: [
        400,
        404,
    ]) func missingOptionalRouteOnAnOlderMiniKeepsOrdinaryFilesQuiet(status: Int) async {
        let service = PullViewerService(
            index: { _ in throw ReviewClientError.server(status) },
            manifest: { _, _ in throw ReviewClientError.unavailable },
            override: { _ in },
        )
        let ordinary = PullViewerBrowser(service, initial: nil)
        await ordinary.refresh()
        #expect(ordinary.targets.isEmpty)
        #expect(ordinary.indexIssue == nil)
        let linked = PullViewerBrowser(
            service,
            initial: ViewerSelection(target: String(repeating: "a", count: 64)),
        )
        await linked.refresh()
        #expect(linked.pending == nil)
        #expect(linked.indexIssue != nil)
    }

    @Test func pinnedViewerLinkIdentifiesOneRecordedState() throws {
        let digest = String(repeating: "a", count: 64), trace = String(repeating: "b", count: 64)
        let reader = PullReader(PullReaderTests().review)
        let selection = try #require(ViewerSelection(target: digest, recording: trace, state: 8))
        let destination = reader.destination(viewer: selection)
        #expect(PullDestination(url: destination.url)?.viewer == selection)
        let file = try #require(reader.review.diff.files.first)
        let mixed = try #require(URL(string: destination.url.absoluteString + "&file=" + file.id))
        #expect(PullDestination(url: mixed) == nil)
        let incomplete =
            try #require(URL(string: destination.url.absoluteString.replacingOccurrences(
                of: "&state=8",
                with: "",
            )))
        #expect(PullDestination(url: incomplete) == nil)
    }

    @Test func recordedActionFindsThePinnedSourceInARepositoryRootModule() throws {
        var manifest = Self.manifest(sourceID: "source", name: "Step")
        let evidence = try JSONDecoder().decode(ProtocolEvidence.self, from: Data(#"""
        {
          "version":1,"revision":"head","folder":"","module":"Model.tla","inputs":{},"tools":{},
          "generatedSHA256":"generated","complete":true,"cases":[{
            "name":"test","config":"model.cfg","outcome":"witness","expected":"fail",
            "matchedExpectation":true,"logSHA256":"trace","steps":[{"number":1,"action":"Step",
            "values":{},"changed":[],"stuttering":false,"sourceLine":1}]
          }]
        }
        """#.utf8))
        manifest.evidence = [evidence]
        let run = try #require(evidence.cases.first)
        let graph = try ProtocolGraph(manifest)
        let playback = ProtocolPlayback(run: run, revision: "head")
        #expect(playback.source(in: manifest, graph: graph)?.id == "source")
        #expect(ProtocolPlayback(run: run, revision: "other")
            .source(in: manifest, graph: graph) == nil)
    }

    @Test func packagedWebKitGraphRendersAndSelectsAnAuthoredLabelAsText() async throws {
        let sourceID = String(repeating: "c", count: 64)
        let name = "Enable <pending>"
        let manifest = Self.manifest(sourceID: sourceID, name: name)
        let graph = try ProtocolGraph(manifest)
        var result: String?
        var error: String?
        let host = UIHostingController(rootView: ProtocolGraphView(
            graph: graph,
            selected: nil,
            side: "both",
            choose: { result = $0 },
            failure: { error = $0.localizedDescription },
        ).reviewRoot())
        try await show(host) { _ in
            var web: WKWebView?
            try await waitForAsync { web = Self.webView(host.view); return web != nil }
            let view = try #require(web)
            try await waitForAsync { view.url != nil && !view.isLoading }
            // Each load can finish before D3 mounts its scene. Use the observed DOM
            // mutation to signal readiness without depending on the speed of WebKit.
            let read = Task { @MainActor in
                try await view.callAsyncJavaScript("""
                const label = await new Promise(resolve => {
                  const find = () => document.querySelector("g .name");
                  if (find()) return resolve(find());
                  const observer = new MutationObserver(() => {
                    if (find()) { observer.disconnect(); resolve(find()); }
                  });
                  observer.observe(document.documentElement, {subtree:true, childList:true});
                });
                label.parentNode.dispatchEvent(new MouseEvent("click", {bubbles:true}));
                return label.textContent;
                """, arguments: [:], in: nil, contentWorld: .world(
                    name: "MrReview.BuiltinProtocol",
                )) as? String
            }
            defer { read.cancel() }
            try await waitForAsync(timeout: .seconds(20)) { result != nil || error != nil }
            #expect(error == nil)
            #expect(result == sourceID)
            if error == nil {
                let label = try await read.value; #expect(label == name)
            }
        }
    }

    private static func manifest(sourceID: String, name: String) -> PullViewerManifest {
        let target = PullViewerTarget(
            id: String(repeating: "d", count: 64),
            viewer: "tla",
            kind: .file,
            path: "Model.tla",
            rule: "Protocol",
            fileIDs: ["file"],
        )
        let source = PullViewerSource(
            id: sourceID,
            side: .new,
            revision: "head",
            path: "Model.tla",
            lines: 1 ... 1,
            fileID: "file",
            text: name,
        )
        let node = PullProtocolNode(
            id: "line",
            name: name,
            kind: "Action",
            detail: name,
            bodyDigest: "digest",
            sourceID: sourceID,
            reads: [],
            writes: [],
        )
        let side = PullProtocolSnapshot(revision: "head", inputs: [], nodes: [node], cases: [])
        return PullViewerManifest(
            format: 1,
            viewer: "tla",
            comparison: "comparison",
            target: target,
            title: "Example",
            summary: "A protocol",
            old: nil,
            new: side,
            changes: [],
            sources: [source],
            warnings: [],
        )
    }

    private static func webView(_ view: UIView) -> WKWebView? {
        if let web = view as? WKWebView {
            return web
        }
        return view.subviews.lazy.compactMap(webView).first
    }

    private static func run(_ states: [Int]) throws -> ProtocolRun {
        let json: [String: Any] = [
            "name": "example",
            "config": "example.cfg",
            "outcome": "witness",
            "expected": "fail",
            "matchedExpectation": true,
            "logSHA256": "abc",
            "steps": states.map { [
                "number": $0,
                "action": "Step",
                "values": ["count": String($0)],
                "changed": ["count"],
                "stuttering": false,
            ] as [String: Any] },
        ]
        return try JSONDecoder().decode(
            ProtocolRun.self,
            from: JSONSerialization.data(withJSONObject: json),
        )
    }
}
