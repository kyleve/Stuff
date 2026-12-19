import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Observation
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

    @Test func aReviewOpensWhenItsActiveSceneCanShowTheRequestedTarget() throws {
        let link = PullReader(review).windowLink
        let epoch = UUID()
        var opens = 0
        func content(_ phase: ScenePhase, pending: Bool) -> some View {
            Text("Review").modifier(ShowingReview(
                generation: epoch,
                awaitingTarget: { pending },
                hideDiscussion: { nil },
                read: { link },
                onRead: { opens += 1 },
            )).environment(\.scenePhase, phase)
        }
        let host = UIHostingController(rootView: content(.background, pending: false))
        try show(host) { _ in
            #expect(!renders { opens > 0 })
            host.rootView = content(.active, pending: true)
            #expect(!renders { opens > 0 })
            host.rootView = content(.active, pending: false)
            try waitFor { opens == 1 }
        }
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
        reader.restore(.init(file: ""))
        #expect(reader.visibleRuleFile == nil)
        reader.leaveLinkedPosition()
        reader.display(patch)
        #expect(reader.rulesPending(file.id))
        #expect(reader.sections.flatMap(\.entries).contains {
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
        #expect(reader.section(file.id)?.patch == patch)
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
        let split = try #require(reader.section(file.id)?.projection)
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
        #expect(reader.section(file.id)?.projection?.rows.count == 5)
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
        let rows = try #require(reader.section(file.id)?.projection?.rows)
        #expect(rows.contains { $0.selected && $0.before?.text == "two" && $0.omitted == 0 })
        #expect(rows.contains { $0.reasons == ["Check addition"] })
        #expect(reader.isHidden(second.id))
        reader.go(reader.destination(second.id))
        #expect(!reader.isHidden(second.id))
        reader.back()
        #expect(reader.isHidden(second.id))
        #expect(reader.target == link)
    }

    @Test func aLatePatchKeepsTheUsersNewReadingPosition() {
        let value = review
        let pin = PullReader(value).destination(file.id, side: .new, lines: 1 ... 1)
        let reader = PullReader(value, pinned: pin)
        reader.leaveLinkedPosition()
        reader.top = .init(file: second.id)
        reader.display(patch)
        #expect(reader.scroll == nil)
        #expect(!ReviewLink.pull(pin.id, pin).matches(reader.windowLink))
    }

    @Test func aSplitRowOnlyMatchesTheSelectedSideUntilTheReaderMovesAway() {
        let value = review
        let pin = PullReader(value).destination(file.id, side: .new, lines: 1 ... 1)
        let reader = PullReader(value, pinned: pin)
        reader.display(patch)
        reader.setSplit(true)
        reader.top = .init(file: file.id, side: .old, line: 1)
        let other = reader.destination(file.id, side: .old, lines: 1 ... 1)
        #expect(ReviewLink.pull(pin.id, pin).matches(reader.windowLink))
        #expect(!ReviewLink.pull(pin.id, other).matches(reader.windowLink))
        reader.top = .init(file: file.id, side: .old, line: 2)
        #expect(!ReviewLink.pull(pin.id, pin).matches(reader.windowLink))
    }

    @Test func aPassingRowCannotCompleteAJumpDuringLayout() throws {
        let reader = PullReader(review)
        let start = PullPosition(file: file.id)
        reader.visibility(.leading, of: start)
        reader.go(reader.destination(second.id))
        let request = try #require(reader.scroll)
        reader.scrolled(request)
        reader.recordVisibility(.leading, of: request.position)
        reader.recordVisibility(.outside, of: request.position)
        let settled = PullPosition(file: file.id, side: .new, line: 1)
        reader.recordVisibility(.leading, of: settled)
        #expect(reader.top == start)
        #expect(reader.scroll === request)

        try waitFor { reader.top == settled }
        #expect(reader.scroll === request)

        reader.recordVisibility(.leading, of: request.position)
        #expect(reader.top == settled)
        try waitFor { reader.scroll == nil }
        #expect(reader.top == request.position)
    }

    @Test func leavingAFileWithoutAnInsertionDoesNotPullTheReaderBack() throws {
        let reader = PullReader(review)
        reader.go(reader.destination(second.id))
        let first = try #require(reader.scroll)
        reader.scrolled(first)
        reader.visibility(.leading, of: first.position)
        reader.go(reader.destination(second.id))
        let repeated = try #require(reader.scroll)
        reader.visibility(.leading, of: first.position)
        #expect(reader.scroll === repeated)
        reader.scrolled(repeated)
        reader.recordVisibility(.outside, of: first.position)
        reader.visibility(.leading, of: .init(file: file.id))
        #expect(reader.scroll == nil)
        #expect(reader.topFile == file.id)
    }

    @Test func aSettledPatchCannotUndoLaterKeyboardScrolling() throws {
        let reader = PullReader(review)
        reader.go(reader.destination(second.id))
        let request = try #require(reader.scroll)
        reader.scrolled(request)
        reader.visibility(.leading, of: request.position)
        reader.display(patch)
        reader.visibility(.leading, of: request.position)

        reader.userPositionedViewport()
        reader.recordVisibility(.outside, of: request.position)
        reader.visibility(.leading, of: .init(file: file.id))
        #expect(reader.scroll == nil)
        #expect(reader.topFile == file.id)
    }

    @Test func lateLayoutCanCorrectTheSameJumpUntilTheReaderScrolls() throws {
        let reader = PullReader(review)
        reader.go(reader.destination(second.id))
        let request = try #require(reader.scroll)
        #expect(reader.nextAlignment(for: request) == .top)
        reader.scrolled(request)
        reader.visibility(.leading, of: request.position)
        #expect(reader.scroll == nil)

        let earlier = PullPosition(file: file.id)
        reader.display(patch)
        reader.visibility(.leading, of: request.position)
        reader.recordVisibility(.outside, of: request.position)
        reader.visibility(.leading, of: earlier)
        #expect(reader.scroll === request)
        reader.scrolled(request)
        reader.visibility(.leading, of: request.position)
        #expect(reader.scroll == nil)

        reader.leaveLinkedPosition()
        reader.recordVisibility(.outside, of: request.position)
        reader.visibility(.leading, of: earlier)
        #expect(reader.scroll == nil)
        #expect(reader.top == earlier)
    }

    @Test func aVisibleClampedJumpDrivesLinksBookmarksAndTheNextChange() throws {
        let reader = PullReader(review)
        let pin = reader.destination(second.id, side: .old, lines: 1 ... 1)
        reader.display(.init(file: second, lines: [
            .init(kind: .header, old: nil, new: nil, text: "@@"),
            .init(kind: .deletion, old: 1, new: nil, text: "last"),
        ], issue: nil))
        reader.visibility(.leading, of: .init(file: file.id))
        reader.go(pin)
        let scroll = try #require(reader.scroll)
        reader.scrolled(scroll)
        #expect(reader.place == nil)
        #expect(!ReviewLink.pull(pin.id, pin).matches(reader.windowLink))
        reader.visibility(.visible, of: scroll.position)
        #expect(reader.current == 1)
        #expect(reader.place == .pull(pin))
        #expect(ReviewLink.pull(pin.id, pin).matches(reader.windowLink))
        #expect(!reader.canStep(1))
        reader.leaveLinkedPosition()
        #expect(reader.current == 0)
        #expect(!ReviewLink.pull(pin.id, pin).matches(reader.windowLink))
    }

    @Test func aFoldIsNotAVisibleLineOrAnExactBookmark() throws {
        let example = PullRuleExample()
        let reader = example.reader()
        let gap = try #require(reader.section(example.file.id)?.projection?.rows
            .first { $0.omitted > 0 })
        let number = try #require(gap.id.line)
        let link = reader.destination(example.file.id, side: gap.id.side, lines: number ... number)
        reader.visibility(.leading, of: gap.id)
        #expect(!ReviewLink.pull(link.id, link).matches(reader.windowLink))
        #expect(reader.place == .pull(reader.destination(example.file.id)))
        reader.reveal(gap)
        #expect(ReviewLink.pull(link.id, link).matches(reader.windowLink))
    }

    @Test func movingWithinAFileAndJumpingBetweenOpenHeadersKeepsTheFeed() {
        let reader = PullReader(review)
        reader.display(patch)
        reader.visibility(.leading, of: .init(file: file.id, side: .old, line: 1))
        withObservationTracking {
            _ = reader.topFile
            _ = reader.summaryFile
        } onChange: {
            Issue.record("Moving within one file invalidated file-level progress")
        }
        reader.visibility(.leading, of: .init(file: file.id, side: .old, line: 2))
        #expect(reader.top?.line == 2)
        #expect(reader.topFile == file.id)

        withObservationTracking {
            _ = reader.sections.flatMap(\.entries)
            _ = reader.sections.map(\.projection)
        } onChange: {
            Issue.record("An ordinary file jump rebuilt the diff")
        }
        reader.go(reader.destination(second.id))
        #expect(reader.scroll?.position == PullPosition(file: second.id))
        reader.go(reader.destination(file.id))
        #expect(reader.scroll?.position == PullPosition(file: file.id))
    }

    @Test func leavingALineLinkAndOpeningACollapsedFileStillUpdatesTheFeed() {
        let reader = PullReader(review)
        reader.display(patch)
        reader.go(reader.destination(file.id, side: .old, lines: 1 ... 1))
        #expect(reader.section(file.id)?.projection?.rows.contains(where: \.selected) == true)
        reader.go(reader.destination(second.id))
        #expect(reader.section(file.id)?.projection?.rows.contains(where: \.selected) == false)
        reader.toggleFile(file.id)
        #expect(!reader.sections.flatMap(\.entries)
            .contains { $0.id.file == file.id && $0.id.line != nil })
        reader.go(reader.destination(file.id))
        #expect(reader.sections.flatMap(\.entries)
            .contains { $0.id.file == file.id && $0.id.line != nil })
    }

    @Test func aJumpPreparesOnlyItsDestinationAndManualScrollingCancelsIt() {
        let reader = PullReader(review)
        reader.display(patch)
        reader.top = .init(file: file.id)
        reader.go(reader.destination(second.id))
        #expect(reader.jumpPatch?.file == second.id)
        #expect(reader.nextPatch == nil)
        reader.leaveLinkedPosition()
        #expect(reader.jumpPatch == nil)
        #expect(reader.scroll == nil)
        reader.go(reader.destination(file.id))
        #expect(reader.jumpPatch == nil)
        #expect(reader.scroll?.position.file == file.id)
    }

    @Test func mismatchedJumpPatchShowsRetryInsteadOfWaitingForever() async {
        let reader = PullReader(review)
        reader.go(reader.destination(file.id))
        let wrong = PullFile(
            id: file.id,
            status: file.status,
            old: nil,
            new: .init(path: "Other.swift", mode: "100644", oid: "other"),
            additions: 1,
            deletions: 2,
        )
        await reader.load(file.id) { _ in .init(file: wrong, lines: [], issue: nil) }
        #expect(reader.jumpPatch == nil)
        #expect(reader.section(file.id)?.issue != nil)
        #expect(reader.section(file.id)?.patch == nil)
        reader.retry(file.id)
        await reader.load(file.id) { _ in patch }
        #expect(reader.section(file.id)?.issue == nil)
        #expect(reader.section(file.id)?.patch == patch)
    }

    @Test func anUnreachableJumpStopsAndLateRetriesCannotMoveTheNextRequest() throws {
        let reader = PullReader(review)
        let leading = PullPosition(file: file.id)
        reader.visibility(.leading, of: leading)
        reader.go(reader.destination(second.id))
        let missed = try #require(reader.scroll)
        #expect(reader.nextAlignment(for: missed) == .top)
        reader.scrolled(missed)
        #expect(reader.nextAlignment(for: missed) == .top)
        for _ in 0 ..< 100 {
            guard reader.nextAlignment(for: missed) != nil else { break }
            reader.scrolled(missed)
        }
        #expect(reader.scroll == nil)
        #expect(!reader.awaitingLink)
        #expect(reader.missedPosition)
        #expect(reader.top == leading)
        reader.go(reader.destination(second.id))
        let replacement = try #require(reader.scroll)
        #expect(reader.nextAlignment(for: missed) == nil)
        reader.scrolled(missed)
        #expect(reader.nextAlignment(for: replacement) == .top)
        #expect(!reader.missedPosition)
        reader.scrolled(replacement)
        reader.visibility(.visible, of: replacement.position)
        #expect(reader.scroll == nil)
        #expect(reader.topFile == second.id)
    }

    @Test func missingAHeaderKeepsThePendingThreadAndExactLine() throws {
        let value = review
        let link = PullDestination(
            id: value.metadata.summary.id,
            registration: value.repository.registration,
            comparison: value.diff.id,
            fileID: file.id,
            side: .old,
            lines: 2 ... 2,
            threadID: "thread",
        )
        let reader = PullReader(value, pinned: link)
        let header = try #require(reader.scroll)
        for _ in 0 ..< 100 {
            guard reader.nextAlignment(for: header) != nil else { break }
            reader.scrolled(header)
        }
        #expect(reader.missedPosition)
        #expect(reader.linkedThread == link)
        reader.display(patch)
        #expect(!reader.missedPosition)
        #expect(reader.scroll?.position == PullPosition(file: file.id, side: .old, line: 2))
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
        #expect(reader.sections.allSatisfy { $0.patch == nil })
        await reader.load(file.id) { context in
            #expect(context > 3)
            return patch
        }
        #expect(reader.section(file.id)?.patch == patch)
    }

    @Test func scrollAndJumpInsideDescriptionWithoutChangingFileDecisions() async throws {
        let original = review
        let body = String(
            repeating: "Read this paragraph before reviewing the change.\n\n",
            count: 32,
        )
        let value = PullReview(
            repository: original.repository,
            metadata: .init(summary: original.metadata.summary, body: body, stack: [], issue: nil),
            diff: original.diff,
            focus: original.focus,
            plans: original.plans,
        )
        let reader = PullReader(value)
        let first = patch
        let last = PullPatch(file: second, lines: [], issue: nil)
        reader.display(first)
        reader.display(last)
        #expect(reader.map.stops.map(\.id) == ["", file.id, second.id])
        #expect(reader.map.position(0) == "2 files")
        #expect(reader.map.position(1) == "File 1/2")
        #expect(reader.map.distance(0, percent: "50%") == "50% through description")
        let host = UIHostingController(rootView: PullDocumentRows(
            reader: reader,
            patch: { id, _ in id == first.file.id ? first : last },
            image: { _, _ in Data() },
        ).frame(width: 360, height: 400).reviewRoot())
        try await show(host) { _ in
            let view = try #require(hostedAccessibilityObjects(in: host.view)
                .compactMap { $0 as? PullCollectionView }.first)
            let path = IndexPath(item: 0, section: 0)
            try await waitForHostedState("Measure the description", in: view) {
                reader.top?
                    .file == "" && (view.layoutAttributesForItem(at: path)?.frame.height ?? 0) >
                    view.bounds.height * 2
            }
            let row = try #require(view.layoutAttributesForItem(at: path)?.frame)
            view.setContentOffset(
                CGPoint(x: 0, y: row.midY - view.adjustedContentInset.top),
                animated: false,
            )
            try await waitForHostedState("Track the same row while scrolling", in: view) {
                reader.mapIndex == 0 && abs(reader.fraction - 0.5) < 0.01
            }
            #expect(reader.place == nil)
            #expect(!reader.canStep(-1))
            await reader.step(1) { _, _ in first }
            try await waitForHostedState("Enter the first change", in: view) {
                reader.mapIndex == 1 && reader.scroll == nil
            }
            #expect(reader.current == 0)
            #expect(reader.canStep(-1))
            reader.back()
            try await waitForHostedState("Restore the description position", in: view) {
                reader.mapIndex == 0 && reader.scroll == nil && abs(reader.fraction - 0.5) < 0.01
            }
            await reader.jump("", fraction: 0.25) { _, _ in
                Issue.record("The description needs no patch")
                return first
            }
            reader.setSplit(true)
            try await waitForHostedState("Scrub to a point in the description", in: view) {
                reader.scroll == nil && abs(reader.fraction - 0.25) < 0.01
            }
            #expect(reader.update(original))
            #expect(reader.map.stops.map(\.id) == [file.id, second.id])
            #expect(reader.map.position(0) == "File 1/2")
        }
    }

    @Test func aShortLastFileKeepsItsVisibleLinkedLineWhenTheScrollIsClamped() async throws {
        let value = review
        let pin = PullReader(value).destination(second.id, side: .old, lines: 1 ... 1)
        let reader = PullReader(value, pinned: pin)
        let first = patch
        let last = PullPatch(file: second, lines: [
            .init(kind: .header, old: nil, new: nil, text: "@@"),
            .init(kind: .deletion, old: 1, new: nil, text: "last"),
        ], issue: nil)
        let host = UIHostingController(rootView: NavigationStack {
            PullFeed(
                reader: reader,
                patch: { id, _ in id == first.file.id ? first : last },
                image: { _, _ in Data() },
            )
        }.reviewRoot())
        try await show(host) { _ in
            try await waitForAsync { ReviewLink.pull(pin.id, pin).matches(reader.windowLink) }
            #expect(reader.place == .pull(pin))
            #expect(reader.current == 1)
        }
    }

    @Test(arguments: [0, 2999])
    func coldLinkReachesTheRequestedLineAfterPatchArrival(intervening: Int) async throws {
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
                patch: { id, context in
                    if id == first.file.id {
                        return first
                    }
                    if id == destination.file.id {
                        // The distant link needs more context before its line
                        // can appear. No mounted status row should be required.
                        if intervening > 0, context == 3 {
                            return PullPatch(
                                file: second,
                                lines: Array(lines.prefix(3)),
                                issue: nil,
                            )
                        }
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
        try await show(host) { _ in
            do {
                try await waitForAsync {
                    reader.top?.file == destination.file.id && reader.top?.line == 75 && reader
                        .scroll == nil
                }
            } catch {
                Issue
                    .record(
                        "Expected old line 75, reached \(String(describing: reader.top)), requested \(String(describing: reader.scroll)), loaded \(reader.sections.filter { $0.patch != nil }.prefix(12).map(\.id))",
                    )
            }
            if intervening > 0 {
                // A jump may prefetch neighbors, but must skip the middle.
                #expect(reader.section(String(intervening / 2))?.patch == nil)
            }
        }
    }

    @Test func focusKeepsBothSidesButMarksOnlyTheExactTarget() throws {
        let reader = PullReader(review)
        reader.display(patch)
        reader.toggleFocus()
        let rows = try #require(reader.section(file.id)?.projection?.rows)
        #expect(rows.contains { $0.before?.old == 2 && !$0.focused && $0.omitted == 0 })
        #expect(rows.contains { $0.after?.new == 1 && $0.focused })
        #expect(rows.contains { $0.omitted == 1 })
    }

    @Test func outsideRangeKeepsExactSourceAndOriginalPatchAfterLimit() async {
        let reader = PullReader(review)
        reader.display(patch)
        let target = reader.destination(file.id, side: .new, lines: 1 ... 8)
        reader.go(target)
        #expect(reader.section(file.id)?.projection?.jump == nil)
        #expect(reader.source(file, side: .new, lines: target.lines)?
            .absoluteString == "https://github.com/owner/project/blob/h/A.swift#L1-L8")
        await reader.load(file.id) { context in
            #expect(context > 3)
            return PullPatch(file: file, lines: [], issue: "Too large")
        }
        #expect(reader.section(file.id)?.patch == patch)
        #expect(reader.warning == "Too large")
    }

    @Test func weightedStripKeepsTinyFilesIndividuallyReachable() {
        let map = ReviewMap([1000, 1, 2999].enumerated().map { i, weight in
            ReviewMap<Int>.Stop(id: i, title: "file", group: String(i), weight: weight)
        })
        #expect(map.location(0, fraction: 0.5) == 0.125)
        let strip = MrReviewStylesheet.default.strip
        let layout = ReviewTrackLayout(
            map: map,
            width: 320,
            displayScale: 2,
            emphasis: .init(group: 0),
            strip: strip,
        )
        let tiny = layout.segment(1)
        #expect(tiny.upperBound - tiny.lowerBound >= strip.filePitch - strip.gap)
        #expect(layout.candidates(at: layout.point(in: 1, fraction: 0.5)) == [1])
        #expect(map.localPosition(1, fraction: 0.375) == 0.375)
        #expect(map.index(1) == 2)
    }

    @Test(arguments: [DynamicTypeSize.large, .accessibility3])
    func longerTitleAndLoadedChangeCountKeepTheSameReadingSpace(size: DynamicTypeSize) throws {
        let map = ReviewMap<String>([
            .init(id: "one", title: "A", group: "one", weight: 1),
            .init(
                id: "two",
                title: String(repeating: "LongFileName", count: 10) + ".swift",
                group: "two",
                weight: 2,
            ),
        ])
        func strip(_ index: Int) -> some View {
            ReviewStrip(
                map: map,
                index: index,
                fraction: index == 0 ? 0 : 0.375,
                detail: { _, _ in index == 0 ? nil : "Change 101/999" },
            ) { _, _ in }.reviewRoot().dynamicTypeSize(size)
        }
        let host = UIHostingController(rootView: strip(0))
        try show(host) { _ in
            func heights() -> [CGFloat] {
                [320.0, 630.0, 980.0].map {
                    host.sizeThatFits(in: CGSize(width: $0, height: 300)).height
                }
            }
            let before = heights()
            if !size.isAccessibilitySize {
                #expect(before[0] > before[2])
            }
            host.rootView = strip(1)
            #expect(heights() == before)
        }
    }

    @Test func readModeFollowsSectionBoundariesEvenWhenThePageLoadsAfterScrubbing() async {
        let page = ReviewDocument(id: "read", path: "Plan.md", title: "Plan", blocks: [
            .init(id: "start", kind: .heading, source: "aa", line: 1, endLine: 1),
            .init(id: "body", kind: .paragraph, source: "bb", line: 2, endLine: 2),
            .init(id: "next", kind: .heading, source: "cccc", line: 5, endLine: 5),
        ])
        let documents = PullDocumentService(
            page: { _, _ in .init(page: page, source: "", links: [:], assets: [:]) },
            asset: { _, _, _ in throw URLError(.notConnectedToInternet) },
        )
        let reader = PullReader(review, documents: documents)
        let section = reader.sections[0]
        section.mode = .read
        await reader
            .jump(file.id, fraction: 0.5) { _, _ in throw URLError(.notConnectedToInternet) }
        #expect(reader.documentJump != nil)
        await reader.readDocument(section)
        #expect(reader.scroll?.position == PullPosition(
            file: file.id,
            side: .new,
            line: 5,
            ordinal: -4,
            blockID: "next",
        ))
        #expect(reader.changeTicks(0) == [0.5])
        #expect(reader.changeLabel(0, fraction: 0.5.nextDown) == "Section 1/2")
        #expect(reader.changeLabel(0, fraction: 0.5) == "Section 2/2")
        await reader.step(-1) { _, _ in throw URLError(.notConnectedToInternet) }
        #expect(reader.scroll?.position.line == 1)
        reader.scroll = nil
        reader.top = .init(file: file.id, side: .new, line: 2, ordinal: -4, blockID: "body")
        #expect(reader.fraction == 0.25)
        #expect(reader.changeLabel(0, fraction: nil) == "Section 1/2")
        await reader.step(1) { _, _ in throw URLError(.notConnectedToInternet) }
        #expect(reader.scroll?.position.line == 5)
        #expect(reader.readsDocument(file.id))

        let interrupted = PullReader(review, documents: documents)
        interrupted.sections[0].mode = .read
        await interrupted
            .jump(file.id, fraction: 0.5) { _, _ in throw URLError(.notConnectedToInternet) }
        interrupted.leaveLinkedPosition()
        await interrupted.readDocument(interrupted.sections[0])
        #expect(interrupted.scroll == nil)
    }

    @Test func steppingSkipsCollapsedHistoryButTheMapCanOpenIt() async {
        let archive = PullArchive(
            series: "plan",
            id: "rev",
            title: "V1",
            created: .distantPast,
            fileIDs: [second.id],
            pages: [:],
        )
        let value = review
        let reader = PullReader(PullReview(
            repository: value.repository,
            metadata: value.metadata,
            diff: value.diff,
            focus: [],
            plans: [],
            archives: [archive],
        ))
        reader.display(patch)
        reader.top = .init(file: file.id, side: .new, line: 1)
        #expect(reader.hidesArchive(second.id))
        #expect(!reader.canStep(1))
        await reader
            .jump(second.id, fraction: nil) { _, _ in throw URLError(.notConnectedToInternet) }
        #expect(!reader.hidesArchive(second.id))
        #expect(reader.scroll?.position.file == second.id)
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

extension PullReaderTests {
    private var twoChanges: PullPatch {
        PullPatch(file: file, lines: patch.lines + [
            .init(kind: .header, old: nil, new: nil, text: "@@"),
            .init(kind: .addition, old: nil, new: 18, text: "late addition"),
        ], issue: nil)
    }

    @Test func previewAndJumpUseTheSameHunkBoundaryThroughFolds() async throws {
        let reader = PullReader(review)
        reader.display(twoChanges)
        let boundary = 5.0 / 7
        #expect(reader.changeTicks(0) == [boundary])
        reader.toggleFocus()
        #expect(reader.changeTicks(0) == [boundary])
        #expect(reader.changeLabel(0, fraction: boundary.nextDown) == "Change 1/2")
        #expect(reader.changeLabel(0, fraction: boundary) == "Change 2/2")
        #expect(reader.target == nil)
        await reader
            .jump(file.id, fraction: boundary) { _, _ in throw URLError(.notConnectedToInternet) }
        let position = try #require(reader.scroll?.position)
        #expect(position == PullPosition(file: file.id, side: .new, line: 18))
        let row = try #require(reader.section(file.id)?.projection?.rows
            .first { $0.id == position })
        #expect(row.selected && row.omitted == 0)
        reader.top = position
        #expect(reader.changeLabel(reader.current, fraction: nil) == "Change 2/2")
        await reader.jump(file.id, fraction: 0) { _, _ in throw URLError(.notConnectedToInternet) }
        #expect(reader.scroll?.position == PullPosition(file: file.id, side: .old, line: 1))
        await reader
            .jump(file.id, fraction: nil) { _, _ in throw URLError(.notConnectedToInternet) }
        #expect(reader.scroll?.position == PullPosition(file: file.id))
        reader.top = reader.scroll?.position
        #expect(reader.changeLabel(0, fraction: nil) == nil)
        #expect(reader.changeLabel(0, fraction: 0) == "Change 1/2")
    }

    @Test func coldStripJumpResolvesOnceAndKeepsOneBackEntry() async {
        let reader = PullReader(review)
        reader.top = .init(file: second.id)
        reader.toggleFile(file.id)
        #expect(reader.changeLabel(0, fraction: 0.9) == nil)
        await reader.jump(file.id, fraction: 0.9) { _, _ in
            #expect(reader.current == 1)
            #expect(reader.scroll == nil)
            #expect(!reader.canGoBack)
            #expect(reader.isHidden(file.id))
            return twoChanges
        }
        #expect(!reader.isHidden(file.id))
        #expect(reader.target == reader.destination(file.id, side: .new, lines: 18 ... 18))
        #expect(reader.scroll?.position.line == 18)
        reader.back()
        #expect(reader.scroll?.position == PullPosition(file: second.id))
        #expect(reader.isHidden(file.id))
        #expect(!reader.canGoBack)
    }

    @Test func resizingKeepsThePatchPositionAndHunkBoundaries() {
        let reader = PullReader(review)
        reader.display(twoChanges)
        let addition = PullPosition(file: file.id, side: .new, line: 1)
        reader.top = addition
        let pin = reader.fraction
        let boundaries = reader.changeTicks(0)
        #expect(pin == 3.0 / 7)
        #expect(reader.changeLabel(0, fraction: 0.69) == "Change 1/2")
        reader.setSplit(true)
        reader.top = reader.scroll?.position
        #expect(reader.top?.side == .old)
        #expect(reader.fraction == pin)
        #expect(reader.changeTicks(0) == boundaries)
        #expect(reader.changeLabel(0, fraction: 0.69) == "Change 1/2")
        reader.setSplit(false)
        reader.top = reader.scroll?.position
        #expect(reader.top == addition)
        #expect(reader.fraction == pin)
    }

    @Test func typingCancelsAColdScrubWithoutMovingTheReader() async throws {
        let host = UIViewController()
        let field = UITextField()
        host.view.addSubview(field)
        let reader = PullReader(review)
        try await show(host) { _ in
            await reader.jump(file.id, fraction: 0.9) { _, _ in
                #expect(field.becomeFirstResponder())
                field.insertText("draft")
                return twoChanges
            }
            #expect(field.isFirstResponder)
            #expect(field.text == "draft")
            #expect(reader.scroll == nil)
            #expect(reader.target == nil)
            #expect(!reader.canGoBack)
            reader.display(twoChanges)
            await reader
                .jump(file.id, fraction: 0.9) { _, _ in throw URLError(.notConnectedToInternet) }
            #expect(reader.scroll?.position.line == 18)
            field.resignFirstResponder()
        }
    }

    @Test func failedOrSupersededScrubLeavesTheNewerSelectionAlone() async throws {
        let reader = PullReader(review)
        let selected = reader.destination(second.id, side: .old, lines: 12 ... 12)
        reader.display(PullPatch(file: second, lines: [
            .init(kind: .deletion, old: 12, new: nil, text: "removed"),
        ], issue: nil))
        reader.go(selected, remember: false)
        let request = try #require(reader.scroll)
        reader.visibility(.leading, of: request.position)
        reader.scrolled(request)
        await reader
            .jump(file.id, fraction: 0.9) { _, _ in throw URLError(.notConnectedToInternet) }
        #expect(reader.moveFailure?.contains(file.path) == true)
        #expect(reader.warning == nil)
        #expect(reader.target == selected)
        #expect(reader.current == 1)
        #expect(reader.scroll == nil)
        #expect(!reader.canGoBack)
        await reader.jump(file.id, fraction: 0.9) { _, _ in
            await reader.jump(file.id, fraction: 0) { _, _ in twoChanges }
            return twoChanges
        }
        #expect(reader.target == reader.destination(file.id, side: .old, lines: 1 ... 1))
        #expect(reader.scroll?.position.line == 1)
        #expect(reader.moveFailure == nil)
        reader.back()
        #expect(!reader.canGoBack)
    }

    @Test func changeStopsUseThePinnedPatchAndKeepOneFileSegment() async {
        let reader = PullReader(review)
        let both = twoChanges
        reader.top = .init(file: file.id)
        await reader.step(1) { id, _ in
            #expect(id == file.id)
            return both
        }
        #expect(reader.target?.side == .old)
        #expect(reader.target?.lines == 1 ... 1)
        reader.setSplit(true)
        reader.toggleFocus()
        // The top edge can stay on the first hunk when the rest fits on screen.
        await reader.step(1) { _, _ in throw URLError(.notConnectedToInternet) }
        #expect(reader.target?.lines == 18 ... 18)
        #expect(reader.target?.side == .new)
        #expect(reader.scroll?.position.line == 18)
        #expect(reader.map.stops.count == 2)
        await reader.step(-1) { _, _ in throw URLError(.notConnectedToInternet) }
        #expect(reader.target?.lines == 1 ... 1)
        #expect(!reader.canStep(-1))
        await reader.step(1) { _, _ in both }
        await reader.step(1) { id, _ in
            #expect(id == second.id)
            return PullPatch(file: second, lines: [
                .init(kind: .header, old: nil, new: nil, text: "@@"),
                .init(kind: .deletion, old: 12, new: nil, text: "removed"),
            ], issue: nil)
        }
        #expect(reader.target?.fileID == second.id)
        #expect(!reader.canStep(1))
        await reader.step(-1) { _, _ in throw URLError(.notConnectedToInternet) }
        #expect(reader.target?.lines == 18 ... 18)
    }

    @Test func failedOrSupersededChangeNeverMovesTheReader() async {
        let reader = PullReader(review)
        reader.display(patch)
        reader.top = .init(file: file.id, side: .old, line: 2)
        let origin = reader.navigationID
        await reader.step(1) { _, _ in throw URLError(.notConnectedToInternet) }
        #expect(reader.moveFailure != nil)
        #expect(reader.navigationID == origin)
        #expect(reader.scroll == nil)
        await reader.step(1) { _, _ in
            reader.go(reader.destination(file.id, side: .new, lines: 1 ... 1))
            return PullPatch(file: second, lines: [], issue: nil)
        }
        #expect(reader.target?.fileID == file.id)
        #expect(reader.scroll?.position.side == .new)
        #expect(reader.section(second.id)?.patch == nil)
    }

    @Test func plainNavigationDoesNotClaimModifiedTypingOrEditingKeys() {
        #expect(ReviewMovement.direction("j", modifiers: []) == 1)
        #expect(ReviewMovement.direction("k", modifiers: []) == -1)
        #expect(ReviewMovement.direction("j", modifiers: [.command]) == nil)
        #expect(ReviewMovement.direction("k", modifiers: [.option]) == nil)
        #expect(ReviewMovement.direction(.upArrow, modifiers: [.shift]) == nil)
        #expect(ReviewMovement.direction(.downArrow, modifiers: [.command, .shift]) == 1)
    }
}

extension PullReaderTests {
    @Test func keyboardLeavesUIKitEditingAndSelectionAlone() throws {
        let host = UIViewController()
        let field = UITextField()
        let text = UITextView()
        text.isEditable = false
        text.isSelectable = true
        text.text = "Select this passage."
        host.view.addSubview(field)
        host.view.addSubview(text)
        try show(host) { _ in
            #expect(field.becomeFirstResponder())
            #expect(ReadingResponder.editing)
            field.insertText("jk")
            #expect(field.text == "jk")
            #expect(text.becomeFirstResponder())
            #expect(ReadingResponder.editing)
            text.resignFirstResponder()
            try waitFor { !ReadingResponder.editing }
        }
    }
}

extension PullReaderTests {
    @Test func editingDuringAPatchReadCancelsOnlyTheDeferredJump() async throws {
        let host = UIViewController()
        let field = UITextField()
        host.view.addSubview(field)
        let reader = PullReader(review)
        reader.top = .init(file: file.id)
        try await show(host) { _ in
            await reader.step(1) { _, _ in
                #expect(field.becomeFirstResponder())
                field.insertText("jk")
                return patch
            }
            #expect(reader.target == nil)
            #expect(field.isFirstResponder)
            #expect(field.text == "jk")
            reader.display(patch)
            await reader.step(1) { _, _ in throw URLError(.notConnectedToInternet) }
            #expect(reader.target?.lines == 1 ... 1)
            field.resignFirstResponder()
        }
    }
}

extension PullReader {
    /// Model one completed layout for tests that step through settled positions.
    func visibility(_ visibility: Visibility, of row: PullPosition) {
        recordVisibility(visibility, of: row)
        publishViewport()
    }
}
