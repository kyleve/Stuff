import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Observation
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct PullFileTreeTests {
    private func file(_ id: String, _ path: String, from original: String? = nil) -> PullFile {
        PullFile(
            id: id,
            status: original == nil ? "A" : "R",
            old: original.map { .init(path: $0, mode: "100644", oid: "before") },
            new: .init(path: path, mode: "100644", oid: "after"),
            additions: 2,
            deletions: 1,
        )
    }

    private func review(
        _ files: [PullFile],
        focus: [PullFocus] = [],
        archives: [PullArchive]? = nil,
    ) -> PullReview {
        let sample = PullRuleExample().review
        return PullReview(
            repository: sample.repository,
            metadata: sample.metadata,
            diff: .init(id: "pair", base: "b", mergeBase: "m", head: "h", files: files),
            focus: focus,
            plans: [],
            archives: archives,
        )
    }

    @Test func sharedFoldersFollowDiffOrderAndSearchRevealsRenamesTemporarily() throws {
        let reader = PullReader(review([
            file("first", "Audio/Input.swift"),
            file("renamed", "Audio/Meter/Levels.swift", from: "Legacy/Gain.swift"),
            file("other", "Audio/Meter/Other/Levels.swift"),
            file("last", "Audio/Meter/Scale.swift"),
            PullReaderTests().second,
        ]))
        let tree = reader.fileTree
        func rows(_ query: String = "") -> [PullFileTree.Row] {
            tree.rows(query: query, reader: reader)
        }
        #expect(rows().compactMap { $0.file?.id } == ["first", "renamed", "other", "last", "b"])
        let nested = try #require(rows().first { $0.file?.id == "other" })
        #expect(nested.ancestors.map(\.name) == ["Audio", "Meter", "Other"])
        #expect(nested.ends == IndexSet([0, 2]))
        let meter = try #require(nested.ancestors.first { $0.name == "Meter" })
        tree.toggle(meter)
        let folder = try #require(rows().first { $0.folder == meter })
        #expect(folder.count == 3)
        #expect(folder.contains("other"))
        #expect(!folder.contains("first"))
        #expect(rows().compactMap { $0.file?.id } == ["first", "b"])
        #expect(rows("legacy").compactMap { $0.file?.id } == ["renamed"])
        #expect(rows("levels").compactMap { $0.file?.id } == ["renamed", "other"])
        #expect(rows().first { $0.folder == meter }?.expanded == false)
        try tree.toggle(#require(nested.ancestors.first))
        tree.reveal("other")
        #expect(rows().first { $0.file?.id == "other" }?.id == nested.id)
    }

    @Test func visuallyEqualGitFoldersAndRepeatedRunsAreIndependent() throws {
        let reader = PullReader(review([
            file("first", "caf\u{E9}/a"),
            file("other", "cafe\u{301}/b"),
            file("root", "README.md"),
            file("last", "caf\u{E9}/c"),
        ]))
        let tree = reader.fileTree
        let rows = tree.rows(query: "", reader: reader)
        #expect(Set(rows.compactMap(\.folder)).count == 3)
        try tree.toggle(#require(rows.first?.folder))
        let remaining = tree.rows(query: "", reader: reader)
        #expect(remaining.compactMap { $0.file?.id } == ["other", "root", "last"])
    }

    @Test func largeTreeRevealsTheDestinationWithoutExpandingOtherBranches() throws {
        let reader = PullReader(review((0 ..< 240).map { index in
            file("\(index)", "Module\(index / 20)/Sources/File\(index).swift")
        }))
        let tree = reader.fileTree
        func visible(_ id: String, matching query: String = "") -> Bool {
            tree.visibleID(for: id, query: query, reader: reader) == .file(id)
        }
        #expect(visible("0"))
        #expect(!visible("239"))
        #expect(visible("239", matching: "file239"))
        #expect(!visible("239"))
        tree.follow("239")
        #expect(visible("239"))
        #expect(!visible("140"))
        #expect(!visible("239", matching: "file140"))
        #expect(visible("239"))
        try tree.toggle(#require(tree.ancestors(of: "239").first))
        tree.follow("239")
        #expect(!visible("239"))
        tree.follow("")
        tree.follow("239")
        #expect(visible("239"))
    }

    @Test func collapsedFolderAndMapRefreshFocusAndCriticalityIndependently() throws {
        let example = PullRuleExample()
        let placed = PullFocus(reason: "Check", fileID: "a", side: .new, lines: 1 ... 1, issue: nil)
        let stale = PullFocus(reason: "Moved", fileID: "a", side: nil, lines: nil, issue: "Changed")
        let value = review(
            [file("a", "Source/A.swift"), file("b", "Source/B.swift")],
            focus: [placed, stale],
        )
        let reader = PullReader(value, rules: PullRuleService(
            read: { _ in throw URLError(.unsupportedURL) },
            write: { _, _, _ in throw URLError(.unsupportedURL) },
            preview: { .init() },
        ))
        let tree = reader.fileTree
        func folder() throws -> PullFileTree.Row {
            try #require(tree.rows(query: "", reader: reader).first)
        }
        let source = try folder()
        try tree.toggle(#require(source.folder))
        #expect(source.focusCount == 1)
        #expect(reader.fileMarkers["a"]?.focusCount == 1)
        #expect(reader.rulesPending("a") && reader.rulesPending("b"))
        reader.install(example.result(.critical), file: "b")
        let highlighted = try folder()
        #expect(highlighted.critical && !highlighted.expanded)
        #expect(reader.fileMarkers["b"]?.critical == true)
        let next = PullReview(
            repository: value.repository,
            metadata: value.metadata,
            diff: value.diff,
            focus: [],
            plans: [],
        )
        #expect(reader.update(next))
        let refreshed = try folder()
        #expect(refreshed.focusCount == 0 && refreshed.critical)
        #expect(reader.fileMarkers["a"] == nil)
        reader.toggleRules()
        let cleared = try folder()
        #expect(!cleared.critical && !cleared.expanded)
        #expect(reader.fileMarkers.isEmpty)
    }

    @Test func anImageRangeSettlesAtTheImageAndLeavesTheNextLinkUsable() throws {
        let sample = PullReaderTests()
        let value = review([file("image", "Snapshots/Text.png"), sample.file])
        let pin = PullReader(value).destination("image", side: .new, lines: 1 ... 1)
        let reader = PullReader(value, pinned: pin)
        let header = try #require(reader.scroll)
        #expect(header.position == PullPosition(file: "image"))
        #expect(reader.warning != nil && reader.jumpPatch == nil)
        reader.scrolled(header)
        reader.visibility(.leading, of: header.position)
        #expect(!reader.awaitingLink && reader.scroll == nil)
        reader.go(reader.destination(sample.file.id, side: .new, lines: 1 ... 1))
        #expect(reader.warning == nil && reader.jumpPatch?.file == sample.file.id)
        reader.display(sample.patch)
        let line = try #require(reader.scroll)
        #expect(line.position.line == 1)
        reader.scrolled(line)
        reader.visibility(.leading, of: line.position)
        #expect(!reader.awaitingLink && reader.top == line.position)
    }

    @Test func hidingAnArchivedHeaderRestoresHistoryAndLoadsTheNextPatch() async throws {
        let archive = PullArchive(
            series: "plans",
            id: "v1",
            title: "Earlier",
            created: .distantPast,
            fileIDs: ["log", "saved"],
            pages: [:],
        )
        let sample = PullReaderTests()
        let value = review([
            file("log", "History/log.md"),
            file("saved", "History/file.source"),
            sample.file,
        ], archives: [archive])
        let example = PullRuleExample()
        let reader = PullReader(value, rules: .init(
            read: { _ in example.result(.critical) },
            write: { _, _, _ in throw CancellationError() },
            preview: { .init() },
        ))
        await reader.readRules("saved")
        let header = try #require(reader.section("saved")?.entries.first?.id)
        reader.top = header
        reader.toggleRules()
        #expect(reader.section("saved")?.entries.isEmpty == true)
        #expect(reader.scroll?.position == PullPosition(file: "log", ordinal: PullPosition.history))
        let host = UIHostingController(rootView: PullDocumentRows(
            reader: reader,
            patch: { _, _ in sample.patch },
            image: { _, _ in Data() },
        ).frame(width: 360, height: 550).reviewRoot())
        try await show(host) { _ in
            try await waitForHostedState("Load the next visible patch", in: host.view) {
                reader.scroll == nil && reader.section(sample.file.id)?.patch == sample.patch
            }
        }
    }

    @Test func readingRegularImageRulesKeepsTheCachedNavigator() {
        let example = PullRuleExample()
        let reader = PullReader(
            review([file("image", "Snapshots/Text.png")]),
            rules: PullRuleService(
                read: { _ in throw URLError(.unsupportedURL) },
                write: { _, _, _ in throw URLError(.unsupportedURL) },
                preview: { .init() },
            ),
        )
        let tree = reader.fileTree
        _ = tree.rows(query: "", reader: reader)
        withObservationTracking {
            _ = tree.rows(query: "", reader: reader)
            _ = reader.fileMarkers
        } onChange: {
            Issue.record("Reading ordinary image rules invalidated the tree or map")
        }
        reader.install(example.result(.regular), file: "image")
        #expect(!reader.rulesPending("image"))
    }

    @Test func hiddenHistoryDoesNotLeaveEmptyFoldersAndSearchDoesNotUnfoldIt() {
        let archive = PullArchive(
            series: "Plans",
            id: "revision",
            title: "Earlier",
            created: .distantPast,
            fileIDs: ["saved"],
            pages: [:],
        )
        let reader = PullReader(review([
            file("saved", "History/version/README.md.source"),
            file("draft", "README.md"),
        ], archives: [archive]))
        func ids(_ query: String = "") -> [PullFileTree.ID] {
            reader.fileTree.rows(query: query, reader: reader).map(\.id)
        }
        #expect(ids() == [.file("draft")])
        #expect(ids("source").contains(.file("saved")))
        #expect(ids() == [.file("draft")])
        reader.toggleArchive(archive)
        #expect(ids().contains(.file("saved")))
        reader.toggleArchive(archive)
        #expect(ids() == [.file("draft")])
        reader.toggleEverything()
        #expect(ids().contains(.file("saved")))
    }
}
