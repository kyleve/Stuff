import MrReviewAPI
@testable import MrReviewUI
import Observation
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct PullFileSectionTests {
    @Test func scrollReviewRequiresTheVisibleWholePatch() throws {
        let example = PullRuleExample()
        let reader = PullReader(example.review)
        let section = try #require(reader.section(example.file.id))
        #expect(!reader.canReviewByScrolling(section))
        reader.display(example.patch)
        #expect(reader.canReviewByScrolling(section))
        reader.toggleFile(section.id)
        #expect(!reader.canReviewByScrolling(section))
        reader.toggleFile(section.id)
        reader.retry(section.id, more: true)
        #expect(!reader.canReviewByScrolling(section))
        let folded = example.reader()
        let hidden = try #require(folded.section(section.id))
        #expect(!folded.canReviewByScrolling(hidden))
        folded.toggleEverything()
        #expect(folded.canReviewByScrolling(hidden))
        folded.toggleFocus()
        #expect(!folded.canReviewByScrolling(hidden))
    }

    @Test func ordinaryRulesDoNotInvalidateRowsOrOtherFileHeaders() throws {
        let fixture = PullReaderTests()
        let normal = PullRuleExample().result(.regular)
        let reader = PullReader(fixture.review, rules: PullRuleService(
            read: { _ in normal },
            write: { _, _, _ in normal },
            preview: { .init() },
        ))
        reader.display(fixture.patch)
        let file = fixture.file.id
        let section = try #require(reader.section(file))
        reader.top = PullPosition(file: file, side: .new, line: 1)
        withObservationTracking {
            _ = section.entries
            _ = section.projection
            _ = reader.classification(fixture.second.id)
            _ = reader.rulesPending(fixture.second.id)
        } onChange: {
            Issue.record("A regular classification invalidated rendered text or another file")
        }
        reader.install(normal, file: file)
        reader.install(PullRuleExample().result(.regular), file: file)
        #expect(!reader.rulesPending(file))
        #expect(reader.rulesPending(fixture.second.id))
        #expect(reader.scroll == nil)
    }

    @Test func changedPresentationWinsOverInFlightRowPreparation() async throws {
        let fixture = PullRuleExample()
        let reader = fixture.reader()
        let prepared = await reader.prepare(fixture.patch)
        let other = PullReader(fixture.review)
        other.setSplit(true)
        other.go(other.destination(fixture.file.id, side: .new, lines: 10 ... 10))
        other.display(fixture.patch, prepared: prepared)
        let selected = other.sections[0].projection?.rows.first(where: \.selected)
        let row = try #require(selected)
        #expect(row.before?.old == 10)
        #expect(row.after?.new == 10)
        #expect(other.scroll?.position == row.id)
    }

    @Test func loadingAndFoldingOneFileKeepsAnotherFileUnchanged() throws {
        let fixture = PullReaderTests()
        let reader = PullReader(fixture.review)
        reader.display(fixture.patch)
        let first = try #require(reader.section(fixture.file.id))
        let second = try #require(reader.section(fixture.second.id))
        withObservationTracking {
            _ = first.entries
            _ = first.patch
            _ = first.projection
        } onChange: {
            Issue.record("An unrelated file invalidated the first file")
        }
        let patch = PullPatch(file: second.file, lines: [
            .init(kind: .deletion, old: 1, new: nil, text: "removed"),
        ], issue: nil)
        reader.display(patch)
        #expect(second.entries.contains { $0.id.line == 1 })
        reader.toggleFile(second.id)
        #expect(second.entries.map(\.id) == [PullPosition(file: second.id)])
        #expect(reader.section(first.id) === first)
    }

    @Test func requestingMoreContextInAStationaryCollectionLoadsTheVisibleFile() async throws {
        let fixture = PullReaderTests()
        let reader = PullReader(fixture.review)
        let file = fixture.file.id
        reader.display(fixture.patch)
        var contexts: [Int] = []
        let host = UIHostingController(rootView: PullDocumentRows(
            reader: reader,
            patch: { id, context in
                if id == file {
                    contexts.append(context)
                    return fixture.patch
                }
                return PullPatch(file: fixture.second, lines: [], issue: nil)
            },
            image: { _, _ in throw URLError(.unsupportedURL) },
        ).reviewRoot())
        try await show(host) { _ in
            let status = PullPosition(file: file, ordinal: -2)
            do {
                try await waitForAsync { reader.isVisible(status) }
            } catch {
                Issue
                    .record(
                        "Status row never appeared. Leading row \(String(describing: reader.top)).",
                    )
                return
            }
            reader.retry(file, more: true)
            do {
                try await waitForAsync {
                    contexts.count == 1 && reader.section(file)?.request == nil
                }
            } catch {
                Issue
                    .record(
                        "Stationary retry stalled. Contexts \(contexts), request \(String(describing: reader.section(file)?.request)), leading row \(String(describing: reader.top)).",
                    )
                return
            }
            #expect(contexts == [100])
            #expect(reader.isVisible(status))
        }
    }

    @Test func preparedCellShowsNewTextAndStyleWhenItBecomesVisible() throws {
        let fixture = PullReaderTests()
        let reader = PullReader(fixture.review)
        reader.display(fixture.patch)
        let rows = PullDocumentRows(
            reader: reader,
            patch: { _, _ in fixture.patch },
            image: { _, _ in throw URLError(.unsupportedURL) },
        )
        let coordinator = PullCollection(rows)
        let view = PullCollectionView()
        view.frame = CGRect(x: 0, y: 0, width: 500, height: 640)
        var environment = EnvironmentValues()
        coordinator.attach(view, environment: environment)
        defer { coordinator.stop() }
        let cell = PullCollection.Cell(frame: .zero)
        let path = IndexPath(item: 3, section: 1)
        coordinator.collectionView(view, willDisplay: cell, forItemAt: path)
        let first = try #require(cell.version)
        let replacement = PullPatch(file: fixture.file, lines: fixture.patch.lines.map {
            .init(kind: $0.kind, old: $0.old, new: $0.new, text: $0.text + " revised")
        }, issue: nil)
        reader.display(replacement)
        coordinator.synchronize()
        #expect(cell.version == first)
        coordinator.collectionView(view, willDisplay: cell, forItemAt: path)
        let changed = try #require(cell.version)
        #expect(changed.row == first.row && changed.file != first.file)
        environment.dynamicTypeSize = .accessibility2
        coordinator.update(rows, environment: environment)
        coordinator.synchronize()
        coordinator.collectionView(view, willDisplay: cell, forItemAt: path)
        #expect(cell.version?.appearance != changed.appearance)
    }

    @Test func identicalPatchCompletesContextLookupWithoutRebuildingRows() async throws {
        let fixture = PullReaderTests()
        let reader = PullReader(fixture.review)
        let section = try #require(reader.section(fixture.file.id))
        reader.display(fixture.patch)
        reader.go(reader.destination(section.id, side: .new, lines: 8 ... 8))
        #expect(section.request != nil)
        withObservationTracking {
            _ = section.entries
            _ = section.projection
            _ = section.patch
        } onChange: {
            Issue.record("A byte-identical patch replaced the rendered file")
        }
        await reader.load(section.id) { _ in fixture.patch }
        #expect(section.request == nil)
        #expect(reader.jumpPatch == nil)
        #expect(reader.warning?.contains("available context") == true)
        reader.display(fixture.patch)
    }
}
