import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct PullReadingTests {
    private func reader(verified: Bool = true) -> PullReader {
        let sample = MarkdownPatchExample.review
        let archive = PullArchive(
            series: "Downloads",
            id: "revision",
            title: "Offline guide",
            created: .distantPast,
            fileIDs: ["log", "saved"],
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
        let review = PullReview(
            repository: sample.repository,
            metadata: sample.metadata,
            diff: .init(id: "pair", base: "base", mergeBase: "base", head: "head", files: [
                added("welcome", "Welcome.md"),
                MarkdownPatchExample.file,
                added("log", folder + "CHANGELOG.md"),
                added("saved", folder + "files/README.md.source"),
                added("unrelated", "Notes.md.source"),
            ]),
            focus: [],
            plans: [],
            archives: verified ? [archive] : nil,
        )
        return PullReader(review, documents: .init(
            page: { _, _ in MarkdownPatchExample.document },
            asset: { _, _, _ in Data() },
        ))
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
        #expect(reader.map.stops.count == 5)
        reader.top = try #require(reader.section("log")?.entries.first?.id)
        #expect(reader.topFile == nil)
        #expect(reader.place == nil)
        #expect(reader.readingDestination.fileID == nil)
        reader.go(reader.destination("saved"))
        #expect(!reader.hidesArchive("saved"))
        #expect(reader.readsDocument("saved"))
        #expect(reader.jumpPatch == nil)
        await reader.readDocument(archived)
        #expect(archived.entries.compactMap(\.id.line) == [1, 3, 5, 6])
        #expect(reader.displayPath(archived.file) == "Offline guide · README.md")
        _ = try reader.follow(#require(URL(string: "#what-to-test")), from: archived)
        #expect(reader.scroll?.position.line == 5)
        #expect(reader.scroll?.position.file == "saved")
        _ = try reader.follow(#require(URL(string: "Unrelated.md")), from: archived)
        #expect(reader.moveFailure != nil)
        reader.go(reader.destination("saved", side: .new, lines: 3 ... 3))
        #expect(!reader.readsDocument("saved"))
        #expect(reader.jumpPatch?.file == "saved")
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
        #expect(reader.scroll?.position.line == 5)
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
