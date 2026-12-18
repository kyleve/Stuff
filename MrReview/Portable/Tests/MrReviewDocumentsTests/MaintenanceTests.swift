import Foundation
import MrReviewAPI
@testable import MrReviewDocuments
import Testing

@Test func pauseSurvivesReopenAndRejectsBothMissingEventsAndAValidForeignResolution() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let first = try fixture.apply(fixture.post(fixture.target()))
        let path = fixture.series.appendingPathComponent("review/threads/\(first.recordID).md")
        let original = try Data(contentsOf: path)
        let resolve = DiscussionAction.resolve(threadID: first.recordID, expected: first.eventID)
        try fixture.apply(resolve)
        let foreign = try Data(contentsOf: path)
        try original.write(to: path)
        let id = try library.pause(series: fixture.name)
        let reopened = try PlanLibrary(root: fixture.root)
        #expect(try reopened.maintenanceID(series: fixture.name) == id)
        #expect(try reopened.pause(series: fixture.name) == id)
        #expect(throws: DiscussionError.self) { try fixture.apply(resolve) }
        #expect(throws: DiscussionError.self) { try reopened.read(series: fixture.name) }
        #expect(throws: DiscussionError.self) {
            try reopened.reviewSource(path: "Plans/\(fixture.name)/README.md")
        }
        #expect(try reopened.scan()[fixture.name]?.content == nil)
        #expect(throws: DiscussionError.self) { try reopened.prepare(series: fixture.name) }
        #expect(throws: DiscussionError.self) {
            try reopened.withReviewScope(series: fixture.name) { _ in }
        }
        try FileManager.default.removeItem(at: path)
        #expect(throws: DiscussionError.self) { try reopened.resume(
            series: fixture.name,
            pauseID: id,
        ) }
        try foreign.write(to: path)
        #expect(throws: DiscussionError.self) { try reopened.resume(
            series: fixture.name,
            pauseID: id,
        ) }
        #expect(try reopened.isPaused(series: fixture.name))
        try original.write(to: path)
        try fixture.write("README.md", "# Repaired\n")
        try reopened.resume(series: fixture.name, pauseID: id)
        #expect(try fixture.read().content.pages.first?.title == "Repaired")
        try fixture.apply(resolve)
        let later = try reopened.pause(series: fixture.name)
        #expect(throws: DiscussionError.self) { try reopened.resume(
            series: fixture.name,
            pauseID: id,
        ) }
        #expect(try reopened.maintenanceID(series: fixture.name) == later)
    }
}

@Test func pausedRepairCanAddHistoryButCannotLoseAnEarlierRevision() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let first = try fixture.publish("Initial")
        let scratch = fixture.root.appendingPathComponent("preserved")
        let id = try library.pause(series: fixture.name)
        try FileManager.default.moveItem(at: fixture.folder(first), to: scratch)
        #expect(throws: (any Error).self) { try library.resume(series: fixture.name, pauseID: id) }
        try FileManager.default.moveItem(at: scratch, to: fixture.folder(first))
        try withCheckout { other in
            try fixture.transfer(first, to: other)
            try other.write("README.md", "# Additional page text\n")
            let next = try other.publish("Revised")
            try other.transfer(next, to: fixture)
            try library.resume(series: fixture.name, pauseID: id)
            #expect(try library.check(series: fixture.name).count == 2)
        }
    }
}
