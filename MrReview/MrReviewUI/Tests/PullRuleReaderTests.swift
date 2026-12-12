import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct PullRuleReaderTests {
    let example = PullRuleExample()

    @Test func visibleTextCanFinishClassificationAfterItsLazyHeaderDisappears() async throws {
        let result = example.result()
        let file = example.file.id
        var suspended: CheckedContinuation<Void, Never>?
        let rules = PullRuleService(read: { _ in
            if suspended == nil {
                await withCheckedContinuation { suspended = $0 }
            }
            return result
        }, write: { _, _, _ in result }, preview: { .init() })
        let reader = PullReader(example.review, rules: rules)
        let header = Task.immediate { await reader.readRules(file) }
        let waiting = try #require(suspended)
        reader.display(example.patch)
        reader.top = .init(file: file, side: .new, line: 9)
        header.cancel()
        waiting.resume()
        await header.value
        #expect(reader.section(file)?.decision == nil)
        let visible = try #require(reader.visibleRuleFile)
        await reader.readRules(visible)
        #expect(reader.section(file)?.decision == result)
        #expect(reader.visibleRuleFile == nil)
        #expect(reader.scroll == nil)
        #expect(reader.currentRow?.after?.new == 9)
        #expect(reader.currentRow?.omitted == 0)
        #expect(reader.currentRow?.level == .unimportant)
        #expect(reader.foldedLines(file) == 1)
    }

    @Test func mixedHunkFoldsOnlyTheHashAndRestoresOriginalCoordinates() throws {
        let reader = example.reader()
        let file = example.file.id
        reader.setSplit(true)
        let split = try #require(reader.section(file)?.projection?.rows)
        let gap = try #require(split.first { $0.omitted > 0 })
        #expect(gap.hiddenEdits == 2)
        #expect(split.last?.level == .critical)
        reader.reveal(gap)
        reader.setSplit(false)
        let expanded = try #require(reader.section(file)?.projection?.rows)
        #expect(expanded.allSatisfy { $0.omitted == 0 })
        #expect(expanded.map(\.id) == PullRow.aligned(example.patch, split: false).map(\.id))
    }

    @Test func disclosureCanCloseAgainWithoutHidingAdjacentChanges() throws {
        let reader = example.reader()
        let file = example.file.id
        reader.setSplit(true)
        let gap = try #require(reader.section(file)?.projection?.rows.first { $0.omitted > 0 })
        #expect(gap.disclosureLines == 2)
        reader.reveal(gap)
        #expect(reader.foldedLines(file) == 0)
        let open = try #require(reader.section(file)?.projection?.rows.first { $0.omission != nil })
        #expect(open.id == gap.id)
        #expect(open.disclosureLines == 2)
        reader.fold(open)
        let rows = try #require(reader.section(file)?.projection?.rows)
        #expect(rows.first { $0.id == gap.id }?.omitted == 1)
        #expect(rows.last?.after?.new == 10)
        #expect(rows.last?.level == .critical)
        #expect(reader.foldedLines(file) == 2)
    }

    @Test func aLineLinkOpensAClosedFileAndBackRestoresItsFolds() throws {
        let reader = example.reader()
        let file = example.file.id
        let header = PullPosition(file: file)
        reader.visibility(.leading, of: header)
        reader.toggleFile(file)
        #expect(reader.sections.flatMap(\.entries).map(\.id) == [header])
        let fileLink = reader.destination(file)
        #expect(reader.place == .pull(fileLink))
        #expect(!ReviewLink.pull(fileLink.id, fileLink).matches(reader.windowLink))
        #expect(reader.foldedLines(file) == 4)
        let target = reader.destination(file, side: .new, lines: 9 ... 9)
        reader.go(target)
        let position = try #require(reader.scroll?.position)
        #expect(position == PullPosition(file: file, side: .new, line: 9))
        #expect(reader.sections.flatMap(\.entries).contains { $0.id == position })
        reader.back()
        #expect(reader.scroll?.position == header)
        #expect(reader.isHidden(file))
        reader.toggleFile(file)
        #expect(!reader.isHidden(file))
        #expect(reader.foldedLines(file) == 2)
    }

    @Test func temporaryRevealAndProtectedSettingsRespectFileDisclosure() {
        let reader = example.reader()
        let file = example.file.id
        reader.toggleRules()
        reader.toggleFile(file)
        #expect(reader.foldedLines(file) == 4)
        reader.toggleEverything()
        #expect(!reader.isHidden(file))
        reader.toggleEverything()
        #expect(reader.isHidden(file))
        reader.toggleRules()
        reader.install(example.result(settings: true), file: file)
        reader.toggleFile(file)
        #expect(!reader.isHidden(file))
        #expect(reader.foldedLines(file) == 0)
    }

    @Test func focusedHashRevealsItsPairAndCountsCriticalVersionsOutsideFocus() {
        let focus = PullFocus(
            reason: "Why did this hash change?",
            fileID: example.file.id,
            side: .new,
            lines: 9 ... 9,
            issue: nil,
        )
        let result = PullProjection(
            patch: example.patch,
            split: false,
            focus: [focus],
            only: true,
            target: nil,
            rules: example.result().classification,
        )
        #expect(result.rows.contains { $0.before?.old == 9 && $0.omitted == 0 })
        #expect(result.rows
            .contains { $0.after?.new == 9 && $0.focused && $0.level == .unimportant })
        #expect(result.rows.reduce(0) { $0 + $1.hiddenCritical } == 2)
    }

    @Test func settingsAndExplicitRevealSurviveFiltering() throws {
        let reader = example.reader()
        let file = example.file.id
        reader.toggleFocus()
        #expect(reader.isHidden(file))
        reader.toggleEverything()
        #expect(!reader.isHidden(file))
        reader.toggleEverything()
        #expect(reader.isHidden(file))
        reader.install(example.result(.unimportant, settings: true), file: file)
        #expect(!reader.isHidden(file))
        let rows = try #require(reader.section(file)?.projection?.rows)
        #expect(rows.allSatisfy { $0.omitted == 0 })
    }

    @Test func staleOverrideChoiceAndLateReadCannotUndoReset() async throws {
        let reader = example.reader()
        let file = example.file.id
        let base = try #require(reader.section(file)?.decision)
        await reader.saveLevel(.unimportant, file: file, expected: base.version)
        #expect(reader.isHidden(file))
        let applied = try #require(reader.section(file)?.decision)
        await reader.saveLevel(nil, file: file, expected: applied.version)
        await reader.saveLevel(.unimportant, file: file, expected: applied.version)
        #expect(reader.overrideFailure != nil)
        #expect(!reader.isHidden(file))
        let fresh = example.result()
        var late: PullReader?
        let service = PullRuleService(read: { _ in
            late?.install(fresh, file: file)
            return example.result(.unimportant)
        }, write: { _, _, _ in fresh }, preview: { .init() })
        let delayed = PullReader(example.review, rules: service)
        late = delayed
        await delayed.readRules(file)
        #expect(delayed.section(file)?.decision == fresh)
        late = nil
    }

    @Test func skimKeepsTheEditAndNearestContextOnBothSides() {
        let lines = (1 ... 7).map { n in
            PullLine(
                kind: n == 4 ? .addition : .context,
                old: n == 4 ? nil : n,
                new: n,
                text: String(n),
            )
        }
        let source = PullPatch(file: example.file, lines: lines, issue: nil)
        let result = PullProjection(
            patch: source,
            split: false,
            focus: [],
            only: false,
            target: nil,
            rules: example.result(.skim).classification,
        )
        #expect(result.rows.filter { $0.omitted == 0 }.compactMap { $0.after?.new } == [3, 4, 5])
        #expect(result.rows.filter { $0.omitted != 0 }.map(\.omitted) == [2, 2])
    }

    @Test func loweringAndResettingCountOnlyHighlightsThatDisappear() {
        let result = example.result()
        #expect(result.highlightCount(nil) == 2)
        #expect(result.highlightCount(.critical) == 4)
        #expect(result.highlightCount(.skim) == 0)
    }

    @Test func overlappingRefreshRetainsBothPendingFiles() async {
        let current = example.result()
        let stale = example.result(.unimportant)
        var interrupt: PullReader?
        let service = PullRuleService(read: { _ in
            if let reader = interrupt {
                interrupt = nil
                await reader.invalidateRules()
                return stale
            }
            return current
        }, write: { _, _, _ in current }, preview: { .init() })
        let reader = PullReader(PullReaderTests().review, rules: service)
        interrupt = reader
        for file in reader.review.diff.files {
            reader.reads[file.id] = UUID()
        }
        await reader.invalidateRules()
        for file in reader.review.diff.files {
            #expect(reader.section(file.id)?.decision == current)
            #expect(!reader.rulesPending(file.id))
        }
    }

    @Test func contentOnlyFoldExplainsTheHashEvenWhenItsPathIsRegular() throws {
        let source = example.result().classification
        let hash = try #require(source.ranges.first)
        let rules = PullClassification(
            level: .unimportant,
            file: source.file,
            ranges: [hash],
            settings: false,
            warnings: [],
            criticalCount: 0,
            foldedCount: 1,
            changedCount: 1,
        )
        #expect(rules.file.presentation == .regular)
        #expect(rules.foldReason == "Generated revision identifiers")
        #expect(rules.examples == [hash])
    }

    @Test func requestIncludesOriginalCoordinateAndRuleWithoutChangingTheReader() throws {
        let reader = example.reader()
        let file = example.file
        let result = try #require(reader.section(file.id)?.decision)
        let target = PullRuleTarget(file: file.id, side: .old, line: 9)
        let text = target.request(
            "Keep this variant",
            review: reader.review,
            file: file,
            result: result,
        )
        #expect(text.contains("Package.resolved · old line 9"))
        #expect(text.contains(".mrreview/review.toml line 4"))
        #expect(text.contains("Lockfile hashes"))
        let route = try #require(text.split(separator: "\n").last)
        let url = try #require(URL(string: String(route)))
        #expect(PullDestination(url: url) == reader.destination(
            file.id,
            side: .old,
            lines: 9 ... 9,
        ))
        #expect(reader.section(file.id)?.decision == result)
    }
}
