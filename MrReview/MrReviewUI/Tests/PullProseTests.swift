import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct PullProseTests {
    @Test func formattingKeepsBothSidesAddressableWithoutPlanRegistration() throws {
        let patch = MarkdownPatchExample.patch
        let reader = PullReader(MarkdownPatchExample.review)
        reader.display(patch)
        let file = patch.file.id
        #expect(reader.showsProse(file))
        let rows = try #require(reader.section(file)?.projection?.rows)
        let prose = try #require(reader.section(file)?.prose)
        let title = try #require(prose.passage(patch.lines[1], side: .new))
        #expect(title.role == .heading(1))
        #expect(String(title.text.characters) == "Offline reading")
        let added = try #require(prose.passage(patch.lines[4], side: .new))
        #expect(added.text.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
        let bullet = try #require(prose.passage(patch.lines[8], side: .new))
        #expect(String(bullet.text.characters) == "• Reconnect and check receipt.id.")
        #expect(bullet.text.runs.contains { $0.inlinePresentationIntent == .code })
        reader.toggleSource(file)
        #expect(!reader.showsProse(file))
        reader.display(patch)
        #expect(!reader.showsProse(file))
        #expect(reader.section(file)?.projection?.rows.map(\.id) == rows.map(\.id))
        reader.setSplit(true)
        reader.toggleSource(file)
        #expect(reader.showsProse(file))
        let pair = try #require(reader.section(file)?.projection?.rows
            .first { $0.before?.kind == .deletion })
        #expect(pair.before == patch.lines[3])
        #expect(pair.after == patch.lines[4])
    }

    @Test func codeFencesFollowEachVersionThroughContextAndStopAtGaps() throws {
        let lines: [PullLine] = [
            .init(kind: .deletion, old: 1, new: nil, text: "````sh"),
            .init(kind: .deletion, old: 2, new: nil, text: "```"),
            .init(kind: .context, old: 3, new: 1, text: "# Same line"),
            .init(kind: .context, old: 21, new: 19, text: "## Another hunk"),
        ]
        let prose = try #require(formatted(.init(
            file: MarkdownPatchExample.file,
            lines: lines,
            issue: nil,
        )))
        #expect(prose.passage(lines[2], side: .old) == nil)
        #expect(prose.passage(lines[2], side: .new)?.role == .heading(1))
        #expect(prose.passage(lines[3], side: .old)?.role == .heading(2))
    }

    @Test func tableCellsUseLinksAndStylesOnlyOnTheSideWithAConfirmedHeader() throws {
        let rows: [PullLine] = [
            .init(kind: .context, old: 5, new: 5, text: "| When | What to reuse |"),
            .init(kind: .addition, old: nil, new: 6, text: "| :--- | ---: |"),
            .init(
                kind: .context,
                old: 6,
                new: 7,
                text: #"| [First reader](01-reader.md#checks) | **Share** `x\|y` |"#,
            ),
            .init(kind: .context, old: 16, new: 17, text: "| [Later](docs.md) | Uncertain |"),
        ]
        let patch = PullPatch(file: MarkdownPatchExample.file, lines: rows, issue: nil)
        let prose = try #require(formatted(patch))
        let header = try #require(prose.passage(rows[0], side: .new))
        #expect(String(header.text.characters) == "When  ·  What to reuse")
        #expect(prose.passage(rows[1], side: .new) == nil)
        let text = try #require(prose.passage(rows[2], side: .new)?.text)
        #expect(String(text.characters) == "First reader (01-reader.md#checks)  ·  Share x|y")
        #expect(text.runs.compactMap(\.link).map(\.absoluteString) == [
            "https://github.com/sample/Books/blob/2222222/Plans/Downloads/01-reader.md#checks",
        ])
        #expect(text.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
        #expect(text.runs.contains { $0.inlinePresentationIntent == .code &&
                text[$0.range].characters.elementsEqual("x|y")
        })
        #expect(prose.passage(rows[2], side: .old) == nil)
        #expect(prose.passage(rows[3], side: .new) == nil)
    }

    @Test func fencedAndMismatchedPipeTablesAreLiteral() throws {
        let source = [
            "```md",
            "| Header |",
            "| --- |",
            "| [Literal](a.md) |",
            "```",
            "",
            "| Two | Headers |",
            "| --- |",
            "| [Literal](b.md) |",
        ]
        let rows = source.enumerated().map { index, line in
            PullLine(kind: .context, old: index + 1, new: index + 1, text: line)
        }
        let prose = try #require(formatted(.init(
            file: MarkdownPatchExample.file,
            lines: rows,
            issue: nil,
        )))
        for index in [1, 2, 3, 6, 7, 8] {
            #expect(prose.passage(rows[index], side: .old) == nil)
            #expect(prose.passage(rows[index], side: .new) == nil)
        }
    }

    private func formatted(_ patch: PullPatch) -> PullProse? {
        PullProse(patch, repository: "sample/Books", mergeBase: "1111111", head: "2222222")
    }

    @Test func linksUseTheSelectedSideOfARenameAndKeepTheirSourceVisible() throws {
        let file = PullFile(
            id: "guide",
            status: "R",
            old: .init(path: "Docs/old/Guide.md", mode: "100644", oid: "old"),
            new: .init(path: "New/Guide.md", mode: "100644", oid: "new"),
            additions: 0,
            deletions: 0,
        )
        let line = PullLine(
            kind: .context,
            old: 10,
            new: 3,
            text: "**See** [Read more](other%20page.md#intro)",
        )
        let prose = try #require(formatted(.init(file: file, lines: [line], issue: nil)))
        for (side, path) in [(PullSide.old, "1111111/Docs/old"), (.new, "2222222/New")] {
            let text = try #require(prose.passage(line, side: side)?.text)
            #expect(String(text.characters) == "See Read more (other%20page.md#intro)")
            let destination = "https://github.com/sample/Books/blob/\(path)/other%20page.md#intro"
            #expect(text.runs.compactMap(\.link).map(\.absoluteString) == [destination])
            #expect(text.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
            #expect(text.runs.last?.link == nil)
        }
    }

    @Test func explicitWebLinksAreActiveAndImagesAndCodeStayLiteral() throws {
        let source = "[Web](https://example.com/) ![figure](https://example.com/b.png) \u{60}[literal](notes.md)\u{60} [local](file:///secret)"
        let line = PullLine(kind: .addition, old: nil, new: 2, text: source)
        let patch = PullPatch(file: MarkdownPatchExample.file, lines: [line], issue: nil)
        let text = try #require(formatted(patch)?.passage(line, side: .new)?.text)
        #expect(text.runs.compactMap(\.link).map(\.absoluteString) == ["https://example.com/"])
        #expect(text.runs.allSatisfy { $0.imageURL == nil })
        #expect(String(text.characters).contains("figure (https://example.com/b.png)"))
        #expect(String(text.characters).contains("[literal](notes.md)"))
    }

    @Test func aRenameUsesEachSidesExtensionAndKeepsPlainTextLiteral() throws {
        let line = PullLine(kind: .context, old: 1, new: 1, text: "# **Literal**")
        let file = PullFile(
            id: "a",
            status: "R",
            old: .init(path: "a.swift", mode: "100644", oid: "old"),
            new: .init(path: "a.TXT", mode: "100644", oid: "new"),
            additions: 0,
            deletions: 0,
        )
        let prose = try #require(formatted(.init(file: file, lines: [line], issue: nil)))
        #expect(prose.passage(line, side: .old) == nil)
        let passage = try #require(prose.passage(line, side: .new))
        #expect(passage.role == .body)
        #expect(String(passage.text.characters) == line.text)
    }
}
