import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct ProgressUITests {
    @Test func nextUsesOriginalOrderAndWrapsAcrossSkippedFiles() {
        let source = ProgressReview.pull(PullReader(PullRuleExample().review).destination())
        func file(_ path: String, _ state: ProgressState, changed: Bool = false) -> ProgressFile {
            .init(
                path: path,
                target: .init(review: source, fileID: path, fingerprint: path, generation: UUID()),
                state: state,
                changed: changed,
            )
        }
        let files = [
            file("a", .remaining, changed: true),
            file("b", .skipped),
            file("c", .remaining),
            file("d", .reviewed),
        ]
        let snapshot = ProgressSnapshot(
            review: source,
            version: UUID(),
            current: true,
            files: files,
        )
        #expect(snapshot.remaining.map(\.id) == ["a", "c"])
        #expect(snapshot.next(after: "a")?.file.id == "c")
        #expect(snapshot.next(after: "c")?.wrap == true)
        #expect(snapshot.next(after: "c")?.file.id == "a")
        #expect(snapshot.status("a")?.contains("Changed") == true)
        #expect(files[0].decisionTitle(page: false, folded: 6).contains("6 folded lines"))
    }

    @Test func resumeOnlyRestoresAnUnchangedFileInTheRightOrder() {
        let current = PullReader(PullRuleExample().review).destination()
        let source = ProgressReview.pull(current)
        let old = ProgressReview.pull(.init(
            id: current.id,
            registration: current.registration,
            comparison: "before",
            fileID: "b",
            side: .new,
            lines: 5 ... 5,
        ))
        func file(_ id: String) -> ProgressFile {
            .init(
                path: id,
                target: .init(review: source, fileID: id, fingerprint: id, generation: UUID()),
                state: .remaining,
            )
        }
        let a = file("a"), b = file("b")
        let snapshot = ProgressSnapshot(
            review: source,
            version: UUID(),
            current: true,
            files: [a, b],
        )
        func last(_ location: ProgressReview, _ restored: String?) -> ProgressBookmark {
            .init(
                deviceID: "phone",
                deviceName: "Phone",
                currentDevice: true,
                location: location,
                target: b.target,
                sequence: 1,
                saved: .now,
                restoredFileID: restored,
            )
        }
        #expect(snapshot.resume(from: last(source, "b")) == .place("b", source))
        #expect(snapshot.resume(from: last(old, "b")) == .remaining(a))
        let onlyB = ProgressSnapshot(review: source, version: UUID(), current: true, files: [b])
        #expect(onlyB.resume(from: last(old, "b")) == .place("b", old))
        #expect(onlyB.resume(from: last(old, nil)) == .remaining(b))
    }

    @Test func openingAndRelayingOutAPlanDoNotReplaceItsSavedSection() {
        let top = ProgressReview.plan(.init(reviewID: "plan", pageID: "first"))
        var window = ReadingPosition()
        #expect(!window.shouldSave(top))
        window.moved = true
        #expect(window.shouldSave(top))
        window.saved = top
        #expect(!window.shouldSave(top))
        #expect(!ReadingPosition().shouldSave(top))
    }

    @Test func resumeUsesTheLatestDeviceLineIncludingASaveStillInFlight() {
        let reader = PullReader(PullRuleExample().review)
        let source = ProgressReview.pull(reader.destination())
        let file = reader.review.diff.files[0].id
        let target = ProgressTarget(
            review: source,
            fileID: file,
            fingerprint: "same",
            generation: UUID(),
        )
        func line(_ n: Int) -> ProgressReview {
            .pull(reader.destination(
                file,
                side: .new,
                lines: n ... n,
            ))
        }
        func snapshot(_ n: Int) -> ProgressSnapshot {
            .init(
                review: source,
                version: UUID(),
                current: true,
                files: [.init(path: file, target: target, state: .remaining)],
                bookmarks: [
                    .init(
                        deviceID: "mac",
                        deviceName: "Mac",
                        currentDevice: true,
                        location: line(n),
                        target: target,
                        sequence: Int64(n),
                        saved: .now,
                        restoredFileID: file,
                    ),
                ],
            )
        }
        let original = snapshot(10)
        let newer = snapshot(100)
        let write = ProgressWrite(target: target, action: .bookmark(line(100), sequence: 100))
        #expect(original.resume(from: original.resumeBookmark(pending: [], issues: [:])) == .place(
            file,
            line(10),
        ))
        #expect(original
            .resume(from: original.resumeBookmark(pending: [write], issues: [:])) == .place(
                file,
                line(100),
            ))
        #expect(newer.resume(from: newer.resumeBookmark(pending: [], issues: [:])) == .place(
            file,
            line(100),
        ))
        #expect(original.resumeBookmark(pending: [write], issues: [write.id: "Rejected"])?
            .location == line(10))
        let prior = reader.navigationID
        reader.resume(file, line(100))
        #expect(reader.navigationID != prior)
    }

    @Test func aSplitReplacementCountsBothFoldedLinesAndResumesOnTheRequestedSide() {
        let example = PullRuleExample()
        let reader = example.reader()
        reader.setSplit(true)
        #expect(reader.foldedLines(example.file.id) == 2)
        let original = reader.destination(example.file.id, side: .new, lines: 9 ... 9)
        reader.resume(example.file.id, .pull(original))
        #expect(reader.target == original)
        #expect(reader.projections[example.file.id]?.rows
            .contains { $0.selected && $0.omitted == 0 } == true)
    }
}
