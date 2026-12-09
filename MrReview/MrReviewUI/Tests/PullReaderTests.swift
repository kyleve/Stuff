import Foundation
import MrReviewAPI
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct PullReaderTests {
    let file = PullFile(
        id: "a",
        status: "M",
        old: nil,
        new: .init(path: "A.swift", mode: "100644", oid: "a"),
        additions: 1,
        deletions: 2,
    )
    let second = PullFile(
        id: "b",
        status: "D",
        old: .init(path: "B.swift", mode: "100644", oid: "b"),
        new: nil,
        additions: 0,
        deletions: 1,
    )
    var patch: PullPatch {
        PullPatch(file: file, lines: [
            .init(kind: .header, old: nil, new: nil, text: "@@"),
            .init(kind: .deletion, old: 1, new: nil, text: "one"),
            .init(kind: .deletion, old: 2, new: nil, text: "two"),
            .init(kind: .addition, old: nil, new: 1, text: "three"),
            .init(kind: .context, old: 3, new: 2, text: "same"),
        ], issue: nil)
    }

    var review: PullReview {
        let summary = PullSummary(
            id: .init(repository: "owner/project", number: 42),
            title: "Replace",
            baseRef: "main",
            headRef: "feature",
            base: "b",
            head: "h",
            draft: true,
            state: "OPEN",
        )
        return PullReview(
            repository: .init(
                id: "repo",
                name: summary.id.repository,
                account: "owner",
                registration: UUID(),
            ),
            metadata: .init(summary: summary, body: nil, stack: [], issue: nil),
            diff: .init(id: "pair", base: "b", mergeBase: "m", head: "h", files: [file, second]),
            focus: [.init(
                reason: "Check addition",
                fileID: file.id,
                side: .new,
                lines: 1 ... 1,
                issue: nil,
            )],
            plans: [],
        )
    }

    @Test func cachedTextIsReadableWhileRulesLoadAndRevalidationPreservesPosition() {
        let example = PullRuleExample()
        let rules = PullRuleService(
            read: { _ in example.result() },
            write: { _, _, _ in example.result() },
            preview: { .init() },
        )
        let value = review
        let reader = PullReader(value, rules: rules)
        #expect(reader.nextPatch == nil)
        reader.display(patch)
        #expect(reader.rulesPending(file.id))
        #expect(reader.entries.contains {
            if case .line = $0.kind {
                true
            } else {
                false
            }
        })
        #expect(reader.nextPatch == second.id)
        let position = PullPosition(file: file.id, side: .new, line: 1)
        reader.top = position
        // The lazy header may now disappear. The feed still owns this visible file.
        #expect(reader.visibleRuleFile == file.id)
        let checked = PullReview(
            repository: value.repository,
            metadata: value.metadata,
            diff: value.diff,
            focus: value.focus,
            plans: [.init(series: "plan", phase: nil, destination: nil, issue: nil)],
        )
        #expect(reader.update(checked))
        #expect(reader.review.plans == checked.plans)
        #expect(reader.top == position)
        #expect(reader.patches[file.id] == patch)
        #expect(!reader.update(review)) // Different registration, even with identical files.
        #expect(reader.review == checked)
        reader.top = .init(file: second.id)
        #expect(reader.visibleRuleFile == second.id)
        #expect(reader.nextPatch == nil)
    }

    @Test func pinnedLinkAndBackAcrossIndependentWindows() {
        let first = ReviewNavigation(), other = ReviewNavigation()
        let target = PullReader(review).destination(file.id, side: .new, lines: 1 ... 1)
        first.open(target.url)
        #expect(first.selection == .pull(target.id))
        #expect(first.pinned == target)
        other.open(ReviewDestination(reviewID: "plan", pageID: "page").url)
        #expect(other.selection == .plan("plan"))
        #expect(first.pinned == target)
        first.path = [.plan(.init(reviewID: "plan", pageID: "page"))]
        first.open(target.id.url)
        #expect(first.path.isEmpty)
        #expect(first.pinned == nil)
        #expect(first.selection == .pull(target.id))
    }

    @Test func sideBySideAlignsWithoutMergingCoordinates() throws {
        let reader = PullReader(review)
        reader.display(patch)
        reader.top = .init(file: file.id, side: .new, line: 1)
        reader.setSplit(true)
        let split = try #require(reader.projections[file.id])
        #expect(split.rows.count == 4)
        #expect(split.rows[1].before?.text == "one")
        #expect(split.rows[1].after?.text == "three")
        #expect(split.rows[1].reasons == ["Check addition"])
        #expect(split.rows[2].before?.text == "two")
        #expect(split.rows[2].after == nil)
        #expect(split.rows[3].after?.new == 2)
        #expect(reader.scroll?.position == split.rows[1].id)
        reader.top = split.rows[1].id
        reader.setSplit(false)
        #expect(reader.projections[file.id]?.rows.count == 5)
        #expect(reader.scroll?.position == PullPosition(file: file.id, side: .new, line: 1))
    }

    @Test func pinnedJumpWaitsForPatchAndSurvivesFocus() throws {
        let value = review
        let link = PullReader(value).destination(file.id, side: .old, lines: 2 ... 2)
        let reader = PullReader(value, pinned: link)
        #expect(reader.scroll?.position == PullPosition(file: file.id))
        reader.display(patch)
        #expect(reader.scroll?.position == PullPosition(file: file.id, side: .old, line: 2))
        reader.toggleFocus()
        let rows = try #require(reader.projections[file.id]?.rows)
        #expect(rows.contains { $0.selected && $0.before?.text == "two" && $0.omitted == 0 })
        #expect(rows.contains { $0.reasons == ["Check addition"] })
        #expect(reader.isHidden(second.id))
        reader.go(reader.destination(second.id))
        #expect(!reader.isHidden(second.id))
        reader.back()
        #expect(reader.isHidden(second.id))
        #expect(reader.target == link)
    }

    @Test func secondJumpInSameFileLandsOnTheRequestedLine() {
        let reader = PullReader(review)
        reader.display(patch)
        reader.go(reader.destination(file.id, side: .old, lines: 2 ... 2))
        reader.go(reader.destination(file.id, side: .new, lines: 1 ... 1))
        #expect(reader.scroll?.position == PullPosition(file: file.id, side: .new, line: 1))
    }

    @Test func lateContextCannotReplaceNewerRequest() async {
        let reader = PullReader(review)
        await reader.load(file.id) { _ in
            reader.retry(file.id, more: true)
            return patch
        }
        #expect(reader.patches.isEmpty)
        await reader.load(file.id) { context in
            #expect(context > 3)
            return patch
        }
        #expect(reader.patches[file.id] == patch)
    }

    @Test(arguments: [0, 2999])
    func coldLinkReachesTheRequestedLineAfterPatchArrival(intervening: Int) throws {
        let original = review
        let others = (0 ..< intervening).map { i in
            PullFile(
                id: String(i),
                status: "D",
                old: .init(path: "Extra/\(i).swift", mode: "100644", oid: "old"),
                new: nil,
                additions: 0,
                deletions: 1,
            )
        }
        let files = [file] + others + [second]
        let value = PullReview(
            repository: original.repository,
            metadata: original.metadata,
            diff: .init(
                id: "pair",
                base: "b",
                mergeBase: "m",
                head: "h",
                files: files,
            ),
            focus: original.focus,
            plans: [],
        )
        let link = PullReader(value).destination(second.id, side: .old, lines: 75 ... 75)
        let reader = PullReader(value, pinned: link)
        let lines: [PullLine] = (1 ... 160).map { .init(
            kind: .deletion,
            old: $0,
            new: nil,
            text: "Removed line " + String($0),
        ) }
        let destination = PullPatch(file: second, lines: lines, issue: nil)
        let first = patch
        let host = UIHostingController(rootView: NavigationStack {
            PullFeed(
                reader: reader,
                patch: { id, _ in
                    if id == first.file.id {
                        return first
                    }
                    if id == destination.file.id {
                        return destination
                    }
                    let index = try #require(reader.indices[id])
                    return PullPatch(
                        file: files[index],
                        lines: [.init(kind: .deletion, old: 1, new: nil, text: "Removed")],
                        issue: nil,
                    )
                },
                image: { _, _ in Data() },
            )
        }.reviewRoot())
        try show(host) { _ in
            do {
                try waitFor { reader.top?.file == destination.file.id && reader.top?.line == 75 }
            } catch {
                Issue
                    .record(
                        "Expected old line 75, reached \(String(describing: reader.top)), requested \(String(describing: reader.scroll)), loaded \(reader.patches.keys.sorted().prefix(12))",
                    )
            }
            if intervening > 0 {
                // A jump may prefetch neighbors, but must skip the middle.
                #expect(reader.patches[String(intervening / 2)] == nil)
            }
        }
    }

    @Test func focusKeepsBothSidesButMarksOnlyTheExactTarget() throws {
        let reader = PullReader(review)
        reader.display(patch)
        reader.toggleFocus()
        let rows = try #require(reader.projections[file.id]?.rows)
        #expect(rows.contains { $0.before?.old == 2 && !$0.focused && $0.omitted == 0 })
        #expect(rows.contains { $0.after?.new == 1 && $0.focused })
        #expect(rows.contains { $0.omitted == 1 })
    }

    @Test func outsideRangeKeepsExactSourceAndOriginalPatchAfterLimit() async {
        let reader = PullReader(review)
        reader.display(patch)
        let target = reader.destination(file.id, side: .new, lines: 1 ... 8)
        reader.go(target)
        #expect(reader.projections[file.id]?.jump == nil)
        #expect(reader.source(file, side: .new, lines: target.lines)?
            .absoluteString == "https://github.com/owner/project/blob/h/A.swift#L1-L8")
        await reader.load(file.id) { context in
            #expect(context > 3)
            return PullPatch(file: file, lines: [], issue: "Too large")
        }
        #expect(reader.patches[file.id] == patch)
        #expect(reader.warning == "Too large")
    }

    @Test func weightedStripKeepsSubpixelFilesReachable() {
        let map = ReviewMap([1000, 1, 2999].enumerated().map { i, weight in
            ReviewMap<Int>.Stop(id: i, title: "file", group: String(i), weight: weight)
        })
        #expect(map.location(0, fraction: 0.5) == 0.125)
        #expect(map.candidates(0.25, width: 320) == [0, 1, 2])
        #expect(map.index(1) == 2)
    }

    @Test func planMapCountsEachPassageOnceAcrossNestedHeadings() throws {
        let page = ReviewDocument(id: "page", path: "file.md", title: "Plan", blocks: [
            .init(id: "intro", kind: .paragraph, source: "aa", line: 1, endLine: 1),
            .init(id: "section", kind: .heading, source: "bb", line: 2, endLine: 2, level: 1),
            .init(id: "nested", kind: .heading, source: "cc", line: 3, endLine: 3, level: 2),
            .init(id: "figure", kind: .figure, source: "dd", line: 4, endLine: 4),
        ])
        let map = PlanMap([page])
        #expect(map.map.stops.map(\.weight) == [2, 2, 4])
        let position = try #require(map.location(.init(page: page.id, block: "figure")))
        #expect(position.index == 2)
        #expect(position.fraction == 0.5)
    }
}
