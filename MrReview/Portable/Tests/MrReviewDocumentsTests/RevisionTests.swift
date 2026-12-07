import Foundation
import MrReviewAPI
@testable import MrReviewDocuments
import Synchronization
import Testing

extension Fixture {
    var versions: URL {
        series.appendingPathComponent("review/versions")
    }

    func publish(
        _ title: String,
        request: PreparedRevision? = nil,
        reason: String? = nil,
        order: [String] = [],
        base: String? = nil,
    ) throws -> ReviewRevision {
        let library = try PlanLibrary(root: root)
        let request = try request ?? library.prepare(series: name, reconciling: base != nil)
        return try library.record(
            series: name,
            request: request,
            title: title,
            author: "Reviewer",
            explanation: reason ?? "Follow the request in " +
                Set(request.changes.map(\.path)).sorted()
                .joined(separator: ", ") + ".\n",
            order: order,
            base: base,
        )
    }

    func folder(_ item: ReviewRevision) -> URL {
        versions.appendingPathComponent(RevisionEntry.name(id: item.id, title: item.title))
    }

    func transfer(_ item: ReviewRevision, to other: Fixture) throws {
        try FileManager.default.createDirectory(
            at: other.versions,
            withIntermediateDirectories: true,
        )
        try FileManager.default.copyItem(at: folder(item), to: other.folder(item))
    }
}

@Test func replaysInstalledRequestsBeforeCheckingTheDraftAndRejectsDrift() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let name = fixture.name
        #expect(try library.historyDigest(series: name) == nil)
        let request = try library.prepare(series: name)
        let retry = try JSONDecoder().decode(
            PreparedRevision.self,
            from: JSONEncoder().encode(request),
        )
        #expect(throws: DocumentError.self) { try fixture.publish(
            "First",
            request: request,
            reason: "Only OtherREADME.md",
        ) }
        try fixture.write("README.md", "# Edited")
        #expect(throws: DocumentError.self) { try fixture.publish("First", request: request) }
        try fixture.write("README.md", "# Sample\n")
        let staleParent = try library.prepare(series: name)
        let first = try fixture.publish("First", request: request)
        #expect(throws: DocumentError.self) { try fixture.publish("Late", request: staleParent) }
        let digest = try #require(try library.historyDigest(series: name))
        try fixture.write("README.md", "# Other")
        let second = try fixture.publish("Second")
        #expect(try library.historyDigest(series: name) != digest)
        #expect(second.base == first.id)
        try fixture.write("README.md", "![Missing](missing.png)")
        #expect(throws: DocumentError.self) { try library.prepare(series: name) }
        #expect(try fixture.publish("First", request: retry) == first)
        #expect(throws: DocumentError.self) { try fixture.publish("Changed", request: retry) }
        #expect(throws: DocumentError.self) { try fixture.publish(
            "First",
            request: retry,
            reason: first.explanation + " ",
        ) }
        #expect(try library.check(series: name) == [first, second])
        try withCheckout { other in
            #expect(throws: DocumentError.self) { try other.publish("First", request: retry) }
        }
        try fixture.git("symbolic-ref", "HEAD", "refs/heads/other")
        #expect(throws: DocumentError.self) { try fixture.publish("First", request: retry) }
    }
}

@Test func aBriefRefreshReleasesTheSeriesBeforeTheRecorderRetries() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        var refresh: DiscussionTransaction? = try DiscussionTransaction(
            library: library,
            series: fixture.name,
        )
        let recorder = try library.directory(series: fixture.name)

        // Release the actual competing lock only after the recorder encounters it.
        try recorder.lockSeries {
            #expect(refresh != nil)
            refresh = nil
        }
        #expect(refresh == nil)
        let observer = try library.directory(series: fixture.name)
        withExtendedLifetime(recorder) {
            _ = #expect(throws: DocumentError.self) { try observer.lockSeries(wait: {}) }
        }
    }
}

@Test func aBusySeriesLeavesTheRequestAvailableForAnotherAttempt() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let request = try library.prepare(series: fixture.name)
        try withExtendedLifetime(DiscussionTransaction(library: library, series: fixture.name)) {
            let error = #expect(throws: DocumentError.self) {
                try fixture.publish("First", request: request)
            }
            #expect(error?.errorDescription?.contains("Retry the same request") == true)
        }
        #expect(try library.history(series: fixture.name).isEmpty)
        #expect(try fixture.publish("First", request: request).id == request.id)
    }
}

@Test func concurrentCapturesCannotBothAdvanceOneTip() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let requests = try [
            library.prepare(series: fixture.name),
            library.prepare(series: fixture.name),
        ]
        let installed = Mutex<[String]>([])
        DispatchQueue.concurrentPerform(iterations: requests.count) { index in
            do {
                let revision = try fixture.publish("Same draft", request: requests[index])
                installed.withLock { $0.append(revision.id) }
            } catch is DocumentError {
                // Either the lock or the expected parent should stop the other writer.
            } catch { Issue.record(error) }
        }
        let ids = installed.withLock { $0 }
        #expect(ids.count == 1)
        #expect(try library.check(series: fixture.name).map(\.id) == ids)
    }
}

@Test func reconcilesAllTipsWithExplicitOrderAndPreservesEarlierOrders() throws {
    try withCheckout { left in
        try withCheckout { right in
            let library = try PlanLibrary(root: left.root)
            let a = try left.publish("A")
            try left.transfer(a, to: right)
            try left.write("README.md", "Left")
            let b = try left.publish("B")
            try right.write("README.md", "Right")
            let c = try right.publish("C")
            try right.transfer(c, to: left)
            #expect(try Set(library.history(series: left.name).map(\.id)) == [a.id, b.id, c.id])
            #expect(throws: DocumentError.self) { try library.check(series: left.name) }
            #expect(throws: DocumentError.self) { try library.prepare(series: left.name) }
            #expect(try library.read(series: left.name, revision: c.id)
                .inputs["README.md"] == Data("Right".utf8))
            try left.write("README.md", "Both")
            let request = try library.prepare(series: left.name, reconciling: true)
            #expect(Set(request.changes.compactMap(\.parent)) == [b.id, c.id])
            for invalid in [[a.id, b.id], [b.id, a.id, c.id], [a.id, b.id, c.id, c.id]] {
                #expect(throws: DocumentError.self) { try left.publish(
                    "D",
                    request: request,
                    order: invalid,
                    base: b.id,
                ) }
            }
            let order = [a.id, c.id, b.id]
            let d = try left.publish("D", request: request, order: order, base: b.id)
            #expect(d.order == order + [d.id])
            #expect(d.changes == request.changes)
            let e = try left.publish("E")
            #expect(e.order == d.order + [e.id])
            #expect(try left.publish("D", request: request, order: order, base: b.id) == d)
            #expect(throws: DocumentError.self) { try left.publish(
                "D",
                request: request,
                order: order,
                base: c.id,
            ) }
            #expect(try library.check(series: left.name) == [a, c, b, d, e])
        }
    }
}

@Test func validatesOwnedCopiesAndKeepsAnIntactEarlierViewAvailable() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let first = try fixture.publish("Start")
        try fixture.write("README.md", "# Updated")
        let second = try fixture.publish("Update")
        let folder = fixture.folder(second)
        let source = folder.appendingPathComponent("files/README.md.source")
        let original = try Data(contentsOf: source)
        try Data("# Tampered".utf8).write(to: source)
        #expect(throws: DocumentError.self) { try library.historyDigest(series: fixture.name) }
        #expect(try library.read(series: fixture.name, revision: first.id).content.digest == first
            .digest)
        try FileManager.default.removeItem(at: source)
        try FileManager.default.createSymbolicLink(
            at: source,
            withDestinationURL: fixture.series.appendingPathComponent("README.md"),
        )
        #expect(throws: DocumentError.self) { try library.check(series: fixture.name) }
        try FileManager.default.removeItem(at: source)
        try original.write(to: source)
        #expect(try library.check(series: fixture.name) == [first, second])
        let log = folder.appendingPathComponent("README.md")
        let originalLog = try Data(contentsOf: log)
        try Data("Rewritten".utf8).write(to: log)
        #expect(throws: DocumentError.self) { try library.check(series: fixture.name) }
        try originalLog.write(to: log)
        let inventory = folder.appendingPathComponent("inventory.json")
        let text = try String(contentsOf: inventory, encoding: .utf8)
        try Data(text.replacingOccurrences(of: first.id, with: second.id).utf8).write(to: inventory)
        #expect(throws: DocumentError.self) { try library.check(series: fixture.name) }
    }
}

@Test func tracksOnlyChangedInputsAndReusesRevertedCopies() throws {
    try withCheckout { fixture in
        try fixture.write("README.md", """
        # Scope

        [Notes](extra.md)

        ## Review inputs

        - [Chart](chart.csv)
        """)
        try fixture.write("extra.md", "One")
        try fixture.write("chart.csv", "1")
        let library = try PlanLibrary(root: fixture.root)
        let original = try fixture.publish("Start")
        try fixture.write("extra.md", "Two")
        let notes = try library.prepare(series: fixture.name)
        #expect(notes.changes.map(\.path) == ["extra.md"])
        _ = try fixture.publish("New notes", request: notes)
        try fixture.write("chart.csv", "2")
        let data = try library.prepare(series: fixture.name)
        #expect(data.changes.map(\.path) == ["chart.csv"])
        _ = try fixture.publish("New data", request: data)
        try fixture.write("chart.csv", "1")
        let reverted = try fixture.publish("Undo chart edit")
        let path = try library.archivedPath(
            series: fixture.name,
            revision: reverted.id,
            path: "chart.csv",
        )
        #expect(path.contains(original.id))
        let log = try String(
            contentsOf: fixture.folder(reverted).appendingPathComponent("README.md"),
            encoding: .utf8,
        )
        #expect(log.contains("[chart.csv](../"))
        #expect(log.contains(original.id))
        #expect(!FileManager.default
            .fileExists(atPath: fixture.folder(reverted).appendingPathComponent("files").path))
    }
}

@Test func catchesDuplicateIDsAndUnexpectedFilesAfterAWarmPoll() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let item = try fixture.publish("Original")
        let digest = try library.historyDigest(series: fixture.name)
        #expect(try library.historyDigest(series: fixture.name) == digest)
        let duplicate = fixture.versions.appendingPathComponent(item.id + "-duplicate")
        try FileManager.default.copyItem(at: fixture.folder(item), to: duplicate)
        #expect(throws: DocumentError.self) { try library.historyDigest(series: fixture.name) }
        #expect(throws: DocumentError.self) { try library.read(
            series: fixture.name,
            revision: item.id,
        ) }
        try FileManager.default.removeItem(at: duplicate)
        let extra = fixture.folder(item).appendingPathComponent("extra.txt")
        try Data().write(to: extra)
        #expect(throws: DocumentError.self) { try library.historyDigest(series: fixture.name) }
        try FileManager.default.removeItem(at: extra)
        #expect(try library.historyDigest(series: fixture.name) == digest)
    }
}

@Test func exposesOnlyVerifiedAncestorsWhenLaterCopiesBreakAndDiscoversRepairs() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let name = fixture.name
        let first = try fixture.publish("Start")
        let firstOnly = try library.reviewHistory(series: name)
        #expect(first.changes.map(\.path) == ["README.md"])
        #expect(first.changes.first?.parent == nil)
        try fixture.write("README.md", "# Next")
        let request = try library.prepare(series: name)
        let second = try fixture.publish("Update", request: request)
        #expect(second.changes == request.changes)
        let third = try fixture.publish("Further review")
        let valid = try library.reviewHistory(series: name)
        #expect(valid.issue == nil)
        #expect(valid.revisions == [first, second, third])
        let copy = fixture.folder(second).appendingPathComponent("files/README.md.source")
        let bytes = try Data(contentsOf: copy)
        try FileManager.default.removeItem(at: copy)
        let damaged = try library.reviewHistory(series: name)
        #expect(damaged.issue != nil)
        #expect(damaged.revisions == [first])
        #expect(damaged.digest != nil && damaged.digest != firstOnly.digest && damaged
            .digest != valid.digest)
        #expect(throws: DocumentError.self) { try library.history(series: name) }
        #expect(throws: DocumentError.self) { try library.check(series: name) }
        try bytes.write(to: copy)
        let repaired = try library.reviewHistory(series: name)
        #expect(repaired.issue == nil)
        #expect(repaired.digest == valid.digest)
        try FileManager.default.removeItem(at: fixture.folder(first))
        let unavailable = try library.reviewHistory(series: name)
        #expect(unavailable.revisions.isEmpty)
        #expect(unavailable.digest == nil && unavailable.issue != nil)
    }
}

@Test func limitsExpandedChangesAcrossManyParents() throws {
    let inputs = (0 ..< 400).map { StoredInput(
        path: "chart-\($0).csv",
        owner: "current",
        digest: String(repeating: "a", count: 64),
    ) }
    let parents = (0 ..< 50).map { index in
        RevisionEntry(
            format: 1,
            series: "fixture",
            id: "parent-\(index)",
            title: "Review",
            author: "Owner",
            created: .distantPast,
            digest: "",
            parents: [],
            base: nil,
            order: [],
            inputs: [],
            logDigest: "",
            guidance: nil,
        )
    }
    #expect(throws: DocumentError.self) {
        try RevisionEntry.changes(parents: parents, inputs: inputs)
    }
}
