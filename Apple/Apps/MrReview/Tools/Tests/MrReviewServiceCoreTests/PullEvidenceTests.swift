import Foundation
import MrReviewAPI
import MrReviewDocuments
@testable import MrReviewServiceCore
import Testing

struct PullEvidenceTests {
    @Test(.enabled(if: ProcessInfo.processInfo.environment["MR_REVIEW_TRACE_FIXTURE"] != nil))
    func importsRecordedTrackingComparison() throws {
        let environment = ProcessInfo.processInfo.environment
        let gitPath = try #require(environment["MR_REVIEW_TRACE_FIXTURE"])
        let run = try #require(environment["MR_REVIEW_TRACE_RUN"].flatMap(UUID.init(uuidString:)))
        let temporary = try GitFixture()
        let git = PullGit(root: URL(filePath: gitPath), repository: "kyleve/Stuff")
        let files = PullFiles(
            ruleTrees: RuleTreeCache(),
            patches: PullPatchCache(),
            directory: temporary.directory.appending(path: "reviews"),
            git: git,
        )
        let base = "4a3b56beeb489bdc2f85ae45921464be0f4010fb"
        let head = "3f22b9e022e53678fb06e8b6d49039cf1c4cd27f"
        let summary = PullSummary(
            id: PullID(repository: "kyleve/Stuff", number: 263),
            title: "Tracking",
            baseRef: "base",
            headRef: "head",
            base: base,
            head: head,
            draft: false,
            state: "CLOSED",
        )
        let metadata = PullMetadata(summary: summary, body: nil, stack: [], issue: nil)
        let diff = try git.manifest(
            id: String(repeating: "1", count: 64),
            base: base,
            mergeBase: base,
            head: head,
        )
        let comparison = try files.stage(PinnedPull(metadata: metadata, diff: diff, focus: []))
        try files.publish(comparison)
        let target = PullDestination(
            id: summary.id,
            registration: UUID(),
            comparison: comparison,
            fileID: nil,
            side: nil,
            lines: nil,
        )
        let bytes = try ProtocolReceipts.read(run)
        _ = try files.importEvidence(bytes, target: target, side: .new)
        let folder = "Where/Specifications/TrackingReconciliation"
        let result = try #require(try files.protocolEvidence(
            comparison: comparison,
            folder: folder,
            revision: head,
        ))
        let comparisonDiff = PullDiff(
            id: comparison,
            base: base,
            mergeBase: base,
            head: head,
            files: diff.files,
        )
        let index = ProtocolViewers
            .discover(diff: comparisonDiff, temporaryProtocolRules: true) { _ in nil }
        let modelFolder = try #require(index.targets
            .first { $0.kind == .folder && $0.path == folder })
        var manifest = try ProtocolViewers
            .manifest(target: modelFolder, diff: comparisonDiff) { side, path in
                try git.optionalBlob(
                    commit: side == .old ? base : head,
                    path: path,
                    limit: 256 * 1024,
                )
            }
        manifest.includeEvidence(result)
        #expect(manifest.evidence == [result])
        if let output = environment["MR_REVIEW_TRACE_MANIFEST"] {
            try JSONEncoder().encode(manifest).write(
                to: URL(filePath: output),
                options: .withoutOverwriting,
            )
        }
        let broken = try #require(result.cases.first { $0.name == "broken" })
        let settled = try #require(result.cases
            .first { $0.outcome == "witness" && $0.config == "Current.cfg" })
        let rejection = try #require(result.cases.first { $0.name == "stale-reachability" })
        #expect(result.cases.filter { $0.outcome == "boundedPass" && $0.steps.isEmpty }.count == 4)
        #expect((broken.steps.count, rejection.steps.count, settled.steps.count) == (8, 4, 6))
        let before = try #require(broken.steps.last)
        let after = try #require(settled.steps.last)
        #expect(before.sourceLine == 89 && before.values["published"] == "TRUE" && before
            .values["ingestorActive"] == "FALSE")
        #expect(settled.outcome == "witness" && settled.matchedExpectation)
        #expect(after.values["staleRejected"] == "TRUE" && after
            .values["published"] == "FALSE" && after.values["ingestorActive"] == "FALSE")
        #expect(after.values["taskPhase"] == #"<<"done", "done">>"#)
        #expect(settled.steps
            .contains { $0.sourceLine == 108 && $0.action == "CurrentPermissionCompleteStep" })
    }

    @Test func keepsMatchingCaptureWhenAnotherConfigOrSideIsPresented() async throws {
        let host = try await RuleFixture()
        let folder = "Models/Traffic"
        try FileManager.default.createDirectory(
            at: host.git.tree.checkout.appending(path: folder),
            withIntermediateDirectories: true,
        )
        let input = [
            "manifest.json": "{}",
            "Traffic.tla": "---- MODULE Traffic ----",
            "Lights.cfg": "CONSTANT Red = TRUE",
        ]
        for (name, text) in input {
            try host.git.write(folder + "/" + name, text)
        }
        let head = try host.git.commit("refs/pull/2/head")
        host.snapshot.value.withLock { $0.head = head }
        let review = try await host.library.pullReview(
            id: Fixture.id,
            token: host.token,
            fresh: true,
        )
        let target = PullDestination(
            id: Fixture.id,
            registration: review.repository.registration,
            comparison: review.diff.id,
            fileID: nil,
            side: nil,
            lines: nil,
        )
        let files = await host.library.files(review.repository)
        let hashes = input.mapValues { digest(Data($0.utf8)) }
        func receipt(_ inputs: [String: String]) throws -> Data {
            try JSONSerialization.data(withJSONObject: [
                "version": 1,
                "revision": head,
                "folder": folder,
                "module": "Traffic.tla",
                "complete": true,
                "inputs": inputs,
                "tools": ["tlc": "1.7.4"],
                "generatedSHA256": #require(hashes["Traffic.tla"]),
                "cases": [],
            ])
        }
        let valid = try receipt(hashes)
        _ = try files.importEvidence(valid, target: target, side: .new)
        #expect(throws: (any Error).self) { try files.importEvidence(
            valid,
            target: target,
            side: .old,
        ) }
        var wrong = hashes
        wrong["Lights.cfg"] = digest(Data("different bounds".utf8))
        #expect(throws: (any Error).self) { try files.importEvidence(
            receipt(wrong),
            target: target,
            side: .new,
        ) }
        wrong.removeValue(forKey: "Lights.cfg")
        #expect(throws: (any Error).self) { try files.importEvidence(
            receipt(wrong),
            target: target,
            side: .new,
        ) }
        let saved = try files.protocolEvidence(
            comparison: review.diff.id,
            folder: folder,
            revision: head,
        )
        #expect(saved?.inputs == hashes)
        #expect(try files.protocolEvidence(
            comparison: review.diff.id,
            folder: folder,
            revision: review.diff.mergeBase,
        ) == nil)
        #expect(try files.protocolEvidence(
            comparison: "another comparison",
            folder: folder,
            revision: head,
        ) == nil)
    }
}
