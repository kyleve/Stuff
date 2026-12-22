import Foundation
@testable import MrReviewAPI
import Testing

@Test func playbackBelongsToTheSelectedModelAndConfiguration() throws {
    let cases = ["Current.cfg", "Broken.cfg", "Current.cfg"].enumerated().map { index, config in
        ProtocolRun(
            name: "case-\(index)",
            config: config,
            outcome: "witness",
            expected: "witness",
            matchedExpectation: true,
            property: nil,
            steps: [],
            generated: nil,
            distinct: nil,
            depth: nil,
            logSHA256: "",
            observerInputs: nil,
            detail: nil,
            excerpt: nil,
        )
    }
    let record = ProtocolEvidence(
        version: 1,
        revision: "head",
        folder: "models",
        module: "A.tla",
        inputs: [
            "A.tla": "digest",
            "Current.cfg": "c",
            "Broken.cfg": "b",
        ],
        tools: [:],
        generatedSHA256: "",
        complete: true,
        cases: cases,
    )
    func matches(
        _ path: String,
        module: String = "A.tla",
        digest: String = "digest",
        revision: String = "head",
    ) -> [ProtocolEvidence] {
        let target = PullViewerTarget(
            id: "target",
            viewer: "tla-pluscal",
            kind: .file,
            path: "models/" + path,
            rule: "",
            fileIDs: [],
        )
        let snapshot = PullProtocolSnapshot(revision: revision, inputs: [
            .init(path: "models/" + module, digest: digest, role: "Module", sourceID: "source"),
        ], nodes: [], cases: [])
        var manifest = PullViewerManifest(
            format: 1,
            viewer: target.viewer,
            comparison: "pin",
            target: target,
            title: "",
            summary: "",
            old: nil,
            new: snapshot,
            changes: [],
            sources: [],
            warnings: [],
        )
        manifest.includeEvidence(record)
        manifest.includeEvidence(record)
        return manifest.evidence
    }
    #expect(matches("A.tla") == [record])
    #expect(matches("Other.tla", module: "Other.tla").isEmpty)
    #expect(matches("A.tla", digest: "other").isEmpty)
    #expect(matches("A.tla", revision: "earlier").isEmpty)
    #expect(matches("Unknown.cfg").isEmpty)
    #expect(try #require(matches("Current.cfg").first).cases.map(\.name) == ["case-0", "case-2"])
}
