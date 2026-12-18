import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing
import UIKit

@MainActor
struct PullReadingTests {
    private func reader(verified: Bool = true, focus: [PullFocus] = []) -> PullReader {
        let sample = MarkdownPatchExample.review
        let archive = PullArchive(
            series: "Downloads",
            id: "revision",
            title: "Offline guide",
            created: .distantPast,
            fileIDs: ["log", "saved", "drawing"],
            pages: ["Plans/Downloads/README.md": "saved"],
        )
        func added(_ id: String, _ path: String) -> PullFile {
            PullFile(
                id: id,
                status: "A",
                old: nil,
                new: .init(path: path, mode: "100644", oid: "new"),
                additions: 7,
                deletions: 0,
            )
        }
        let folder = "Plans/Downloads/review/versions/revision/"
        let illustration = "Plans/Downloads/illustrations/flow.svg"
        let edited = PullFile(
            id: "edited",
            status: "M",
            old: .init(path: illustration, mode: "100644", oid: "old"),
            new: .init(path: illustration, mode: "100644", oid: "new"),
            additions: 1,
            deletions: 1,
        )
        let review = PullReview(
            repository: sample.repository,
            metadata: sample.metadata,
            diff: .init(id: "pair", base: "base", mergeBase: "base", head: "head", files: [
                added("welcome", "Welcome.md"),
                MarkdownPatchExample.file,
                added("log", folder + "CHANGELOG.md"),
                added("saved", folder + "files/README.md.source"),
                added("unrelated", "Notes.md.source"),
                added("drawing", folder + "files/illustrations/flow.svg.source"),
                added("unverified", folder + "files/other.svg.source"),
                added("added", "Chart.SVG"),
                edited,
                .init(
                    id: "renamed",
                    status: "R",
                    old: MarkdownPatchExample.file.old,
                    new: edited.new,
                    additions: 1,
                    deletions: 1,
                ),
            ]),
            focus: focus,
            plans: [],
            archives: verified ? [archive] : nil,
        )
        return PullReader(review, documents: .init(
            page: { file, _ in
                guard file == "drawing" || file == "edited" || file == "added" else {
                    return MarkdownPatchExample.document
                }
                let path = file == "added" ? "Chart.SVG" : illustration
                let source = "<svg/>"
                let block = ReviewBlock(
                    id: "figure",
                    kind: .figure,
                    source: source,
                    line: 1,
                    endLine: 1,
                    assetID: "art",
                    text: path,
                )
                return PullMarkdown(
                    page: .init(id: file, path: path, title: path, blocks: [block]),
                    source: source,
                    links: [:],
                    assets: ["art": path],
                )
            },
            asset: { _, _, _ in Data() },
        ))
    }

    @Test(arguments: [true, false])
    func scrollDecisionWaitsForFiguresWhichLoadAfterTheHeader(loaded: Bool) async throws {
        let reader = reader()
        let section = try #require(reader.section("added"))
        #expect(!reader.canReviewByScrolling(section))
        await reader.readDocument(section)
        let block = try #require(section.document?.page.blocks.first)
        #expect(section.pendingFigures.contains(block.id))

        let rows = PullDocumentRows(
            reader: reader,
            patch: { _, _ in throw URLError(.badURL) },
            image: { _, _ in throw URLError(.badURL) },
        )
        let coordinator = PullCollection(rows)
        let index = try #require(reader.indices[section.id]) + 1
        let target = ProgressTarget(
            review: .pull(reader.destination()),
            fileID: section.id,
            fingerprint: "art",
            generation: UUID(),
        )
        var saved = [ProgressTarget]()
        let review = ScrollReview(
            target: { $0 == section.id ? target : nil },
            save: { saved.append($0) },
        )
        let start = ContinuousClock.now
        for step in 0 ... 2 {
            let path = IndexPath(item: step == 1 ? 1 : 0, section: step == 2 ? index + 1 : index)
            let cell = UICollectionViewLayoutAttributes(forCellWith: path)
            cell.frame = CGRect(x: 0, y: 100 * step, width: 300, height: 100)
            if step == 1, loaded {
                section.pendingFigures.remove(block.id)
            }
            coordinator.reviewScroll(
                [cell],
                viewport: CGRect(x: 0, y: 100 * step, width: 300, height: 240),
                motion: .reading,
                review: review,
                now: start + .milliseconds(step * 300),
            )
        }
        #expect(saved == (loaded ? [target] : []))
    }

    @Test func archivesHaveOneDisclosureAndAllDirectDestinationsRemainAddressable() async throws {
        let reader = reader()
        #expect(reader.readsDocument("welcome"))
        #expect(!reader.readsDocument("guide"))
        #expect(!reader.readsDocument("unrelated"))
        let archived = try #require(reader.section("saved"))
        #expect(reader.hidesArchive("saved"))
        #expect(reader.section("log")?.entries.count == 1)
        #expect(archived.entries.isEmpty)
        #expect(reader.map.hasDescription)
        #expect(reader.map.stops.dropFirst().map(\.id) == reader.review.diff.files.map(\.id))
        reader.top = try #require(reader.section("log")?.entries.first?.id)
        #expect(reader.topFile == nil)
        #expect(reader.place == nil)
        #expect(reader.readingDestination.fileID == nil)
        reader.go(reader.destination("saved"))
        #expect(!reader.hidesArchive("saved"))
        #expect(reader.readsDocument("saved"))
        #expect(reader.jumpPatch == nil)
        await reader.readDocument(archived)
        #expect(archived.entries.compactMap(\.id.line) == [1, 3, 6, 7])
        #expect(reader.displayPath(archived.file) == "Offline guide · README.md")
        _ = try reader.follow(#require(URL(string: "#what-to-test")), from: archived)
        #expect(reader.scroll?.position.line == 6)
        #expect(reader.scroll?.position.file == "saved")
        _ = try reader.follow(#require(URL(string: "Unrelated.md")), from: archived)
        #expect(reader.moveFailure != nil)
        reader.go(reader.destination("saved", side: .new, lines: 3 ... 3))
        #expect(!reader.readsDocument("saved"))
        #expect(reader.jumpPatch?.file == "saved")
    }

    @Test func sourceOnARenameToSVGKeepsDeletedMarkdownLiteral() throws {
        let reader = reader()
        let file = try #require(reader.section("renamed")?.file)
        reader[modeFor: file.id] = .changes
        reader.display(.init(file: file, lines: [
            .init(kind: .deletion, old: 1, new: nil, text: "# Deleted"),
            .init(kind: .addition, old: nil, new: 1, text: "<svg/>"),
        ], issue: nil))
        #expect(reader.section(file.id)?.patch != nil)
        #expect(!reader.showsProse(file.id))
    }

    @Test func svgFilesPreviewThePinnedFigureAndKeepTheOriginalDiff() async throws {
        let reader = reader()
        for id in ["added", "edited", "drawing"] {
            let section = try #require(reader.section(id))
            reader.go(reader.destination(id))
            #expect(reader[modeFor: id] == .read)
            #expect(reader.jumpPatch == nil)
            await reader.readDocument(section)
            #expect(section.entries.compactMap(\.id.blockID) == ["figure"])
            reader[modeFor: id] = .changes
            #expect(!reader.readsDocument(id))
            #expect(section.file.isImage == false)
            #expect(section.file.new?.readingFormat == nil)
            reader[modeFor: id] = .read
            reader.go(reader.destination(id, side: .new, lines: 1 ... 1))
            #expect(reader[modeFor: id] == .changes)
            #expect(reader.jumpPatch?.file == id)
        }
    }

    @Test func svgPreviewNeedsARegularFileAndVerifiedArchiveMembership() throws {
        let reader = reader()
        let unverified = try #require(reader.section("unverified"))
        #expect(!reader.canRead(unverified.file))
        let symlink = PullFile(
            id: "link",
            status: "A",
            old: nil,
            new: .init(path: "link.svg", mode: "120000", oid: "link"),
            additions: 1,
            deletions: 0,
        )
        #expect(!reader.canRead(symlink))
        let drawing = try #require(reader.section("drawing"))
        reader.go(reader.destination(drawing.id))
        #expect(reader.readsDocument(drawing.id))
        let review = reader.review
        #expect(reader.update(.init(
            repository: review.repository,
            metadata: review.metadata,
            diff: review.diff,
            focus: [],
            plans: [],
            archives: [],
        )))
        #expect(!reader.canRead(drawing.file))
        #expect(!reader.readsDocument(drawing.id))
    }

    @Test func svgFocusBeforeAndThreadTargetsOpenSource() {
        let reader = reader(focus: [
            .init(reason: "Check line", fileID: "added", side: .new, lines: 1 ... 1, issue: nil),
        ])
        #expect(reader[modeFor: "added"] == .changes)
        reader.go(reader.destination("edited", side: .old))
        #expect(reader[modeFor: "edited"] == .changes)
        reader.present(.read, file: "edited")
        let file = reader.destination("edited")
        reader.go(.init(
            id: file.id,
            registration: file.registration,
            comparison: file.comparison,
            fileID: file.fileID,
            side: nil,
            lines: nil,
            threadID: "thread",
        ))
        #expect(reader[modeFor: "edited"] == .changes)
    }

    @Test func aFailedSVGPreviewStillShowsTheSourcePatch() async throws {
        let review = reader().review
        let reader = PullReader(review, documents: .init(
            page: { _, _ in throw URLError(.notConnectedToInternet) },
            asset: { _, _, _ in Data() },
        ))
        let section = try #require(reader.section("added"))
        await reader.readDocument(section)
        #expect(section.documentIssue != nil)
        reader.present(.changes, file: section.id)
        let line = PullLine(kind: .addition, old: nil, new: 1, text: "<svg/>")
        await reader.load(section.id) { _ in
            PullPatch(file: section.file, lines: [line], issue: nil)
        }
        #expect(section.projection?.rows.first?.after == line)
        #expect(!reader.showsProse(section.id))
    }

    @Test func deferredSectionMovesDoNotStealTheReadersPosition() async throws {
        let reader = reader()
        let section = try #require(reader.section("guide"))
        reader.openDocument("guide", fragment: "what-to-test")
        reader.leaveLinkedPosition()
        await reader.readDocument(section)
        #expect(section.document != nil)
        #expect(reader.scroll == nil)
        reader.openDocument("guide", fragment: "what-to-test")
        #expect(reader.scroll?.position.line == 6)
        reader.present(.source, file: "guide")
        reader.display(MarkdownPatchExample.patch)
        #expect(!reader.showsProse("guide"))
        #expect(section.projection?.rows.isEmpty == false)
        reader.present(.changes, file: "guide")
        #expect(reader.showsProse("guide"))
    }

    @Test func sameLineFiguresKeepTheirIdentityAndResumeAtTheirSourceLine() throws {
        let reader = reader()
        let section = try #require(reader.section("welcome"))
        let page = ReviewDocument(id: "page", path: "Welcome.md", title: "Start", blocks: [
            .init(id: "intro", kind: .paragraph, source: "See the figure.", line: 5, endLine: 5),
            .init(id: "art", kind: .figure, source: "![Art](image.png)", line: 5, endLine: 5),
        ])
        section.document = .init(page: page, source: "", links: [:], assets: [:])
        reader.rebuild(section.id)
        let ids = section.entries.map(\.id)
        #expect(Set(ids).count == 3)
        let last = try #require(ids.last)
        reader.top = last
        reader.restore(last)
        #expect(reader.scroll?.position.blockID == "art")
        reader.scroll = nil
        let saved = reader.place
        #expect(reader.readingDestination.lines == 5 ... 5)
        reader.resume(section.id, saved)
        #expect(reader.scroll?.position.blockID == "art")
    }

    @Test func focusAndExactSourceLinksKeepTheirLineActions() {
        let reader = reader()
        let original = reader.review
        let focus = PullFocus(
            reason: "Double-check",
            fileID: "welcome",
            side: .new,
            lines: 3 ... 3,
            issue: nil,
        )
        let focused = PullReview(
            repository: original.repository,
            metadata: original.metadata,
            diff: original.diff,
            focus: [focus],
            plans: [],
            archives: original.archives,
        )
        #expect(reader.update(focused))
        reader.toggleFocus()
        #expect(!reader.readsDocument("welcome"))
        reader.toggleFocus()
        #expect(reader.readsDocument("welcome"))
        reader.go(reader.destination("welcome", side: .new, lines: 3 ... 3))
        #expect(reader.jumpPatch?.file == "welcome")
    }

    @Test func aFailedPageDoesNotLeaveAHeadingJumpPending() async throws {
        let original = reader().review
        let reader = PullReader(original, documents: .init(
            page: { _, _ in throw URLError(.notConnectedToInternet) },
            asset: { _, _, _ in Data() },
        ))
        reader.openDocument("welcome", fragment: "intro")
        reader.scroll = nil
        let section = try #require(reader.section("welcome"))
        await reader.readDocument(section)
        #expect(reader.documentJump == nil)
        #expect(!reader.awaitingLink)
        #expect(section.documentIssue != nil)
        reader.present(.changes, file: section.id)
        #expect(!reader.readsDocument(section.id))
    }

    @Test func anOldServerOrUnverifiedFolderCannotHideAnEdit() throws {
        let reader = reader(verified: false)
        #expect(!reader.hidesArchive("saved"))
        #expect(!reader.readsDocument("welcome"))
        #expect(!reader.readsDocument("saved"))
        let blob = try #require(reader.section("saved")?.file.new)
        #expect(blob.readingFormat == .markdown)
        #expect(reader.section("unrelated")?.file.new?.readingFormat == nil)
    }
}
