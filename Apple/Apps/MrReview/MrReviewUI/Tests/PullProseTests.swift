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
        let paragraph = try #require(rows.first { $0.after?.new == 3 })
        #expect(paragraph.continuation == [patch.lines[5]])
        let joined = try #require(prose.passage(
            patch.lines[4],
            side: .new,
            continuation: paragraph.continuation,
        ))
        #expect(String(joined.text.characters) ==
            "Check the saved receipt before retrying a download. This keeps a second copy out of the library.")
        #expect(joined.text.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
        let title = try #require(prose.passage(patch.lines[1], side: .new))
        #expect(title.role == .heading(1))
        #expect(String(title.text.characters) == "Offline reading")
        let added = try #require(prose.passage(patch.lines[4], side: .new))
        #expect(added.text.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
        let bullet = try #require(prose.passage(patch.lines[9], side: .new))
        #expect(String(bullet.text.characters) == "• Reconnect and check receipt.id.")
        #expect(bullet.text.runs.contains { $0.inlinePresentationIntent == .code })
        reader.toggleSource(file)
        #expect(!reader.showsProse(file))
        reader.display(patch)
        #expect(!reader.showsProse(file))
        #expect(reader.section(file)?.projection?.rows.count == patch.lines.count)
        reader.setSplit(true)
        reader.toggleSource(file)
        #expect(reader.showsProse(file))
        let pair = try #require(reader.section(file)?.projection?.rows
            .first { $0.before?.kind == .deletion })
        #expect(pair.before == patch.lines[3])
        #expect(pair.after == patch.lines[4])
    }

    @Test func joinedContextPreservesBothCommentTargetsAndRevealsExactLinks() throws {
        let patch = PullPatch(file: MarkdownPatchExample.file, lines: [
            .init(kind: .context, old: 7, new: 11, text: "Read the"),
            .init(kind: .context, old: 8, new: 12, text: "next sentence."),
        ], issue: nil)
        let reader = PullReader(MarkdownPatchExample.review)
        let file = patch.file.id
        reader.display(patch)
        let section = try #require(reader.section(file))
        let first = try #require(section.projection?.rows.first)
        #expect(first.sourceIDs == [
            .init(file: file, side: .old, line: 7),
            .init(file: file, side: .new, line: 11),
            .init(file: file, side: .old, line: 8),
            .init(file: file, side: .new, line: 12),
        ])
        let saved = PullPosition(file: file, side: .new, line: 12)
        #expect(section.entries.first { $0.represents(saved) }?.id == first.id)
        #expect(!section.entries
            .contains { $0.represents(.init(file: file, side: .old, line: 12)) })
        let anchor = try #require(reader.codeAnchor(patch.file, side: .new, lines: 12 ... 12))
        reader.recordVisibility(.leading, of: first.id)
        #expect(!reader.shows(anchor))
        reader.restore(saved)
        #expect(reader.scroll?.position == first.id)
        reader.go(reader.destination(file, side: .new, lines: 12 ... 12))
        let linked = try #require(section.projection?.rows.first { $0.selected })
        #expect(linked.after?.new == 12)
        #expect(reader.scroll?.position == linked.id)
        reader.recordVisibility(.leading, of: linked.id)
        #expect(reader.shows(anchor))
        reader.setSplit(true)
        #expect(section.projection?.rows.count == 2)
    }

    @Test func changesRespectMarkdownBoundaries() throws {
        let lines = [
            "Soft",
            "wrap  ",
            "Hard\\",
            "break",
            "",
            "## Heading",
            "1. One",
            "2. Two",
            "   continued",
            "> One",
            "> two",
            "Next",
            "~~~",
            "first",
            "second",
            "~~~",
            "retry | 3",
            "drop | 2",
        ].enumerated().map { index, source in
            PullLine(kind: .addition, old: nil, new: index + 1, text: source)
        }
        let patch = PullPatch(file: MarkdownPatchExample.file, lines: lines, issue: nil)
        let reader = PullReader(MarkdownPatchExample.review)
        reader.display(patch)
        let rows = try #require(reader.section(patch.file.id)?.projection?.rows)
        #expect(rows.flatMap(\.continuation).map(\.new) == [2, 9, 11])
        reader.setSplit(true)
        #expect(reader.section(patch.file.id)?.projection?.rows.count == lines.count)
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

    @Test func clippedCodeStaysLiteralWithoutTurningTheClosingFenceIntoAnOpener() throws {
        let lines: [PullLine] = [
            .init(kind: .context, old: 7, new: 5, text: "# Comment"),
            .init(kind: .deletion, old: 8, new: nil, text: "```"),
            .init(kind: .context, old: 9, new: 6, text: "## Next section"),
            .init(kind: .addition, old: nil, new: 24, text: "**literal**"),
        ]
        let prose = try #require(formatted(.init(
            file: MarkdownPatchExample.file,
            lines: lines,
            issue: nil,
            oldCodeLines: IndexSet([7, 8]),
            newCodeLines: IndexSet(integer: 24),
        )))
        #expect(prose.passage(lines[0], side: .old) == nil)
        #expect(prose.passage(lines[0], side: .new)?.role == .heading(1))
        #expect(prose.passage(lines[1], side: .old) == nil)
        #expect(prose.passage(lines[2], side: .old)?.role == .heading(2))
        #expect(prose.passage(lines[3], side: .new) == nil)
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
        #expect(header.table?.headers.map { String($0.characters) } == ["When", "What to reuse"])
        #expect(header.table?.showsHeader == true)
        #expect(prose.passage(rows[1], side: .new) == nil)
        let cells = try #require(prose.passage(rows[2], side: .new)?.table?.cells)
        #expect(cells.map { String($0.characters) } == [
            "First reader (01-reader.md#checks)",
            "Share x|y",
        ])
        let text = try #require(cells.last)
        #expect(cells.first?.runs.compactMap(\.link).map(\.absoluteString) == [
            "https://github.com/sample/Books/blob/2222222/Plans/Downloads/01-reader.md#checks",
        ])
        #expect(text.runs.contains { $0.inlinePresentationIntent == .stronglyEmphasized })
        #expect(text.runs.contains { $0.inlinePresentationIntent == .code &&
                text[$0.range].characters.elementsEqual("x|y")
        })
        #expect(prose.passage(rows[2], side: .old) == nil)
        #expect(prose.passage(rows[3], side: .new) == nil)
    }

    @Test func clippedTablesUseTheirOwnVersionsAndKeepBothSourcePositions() async throws {
        let patch = PullTableExample.patch
        var requested: Set<PullSide> = []
        let reader = PullReader(PullTableExample.review, documents: .init(
            page: { id, side in
                #expect(id == patch.file.id)
                requested.insert(side)
                return PullMarkdown(
                    page: .init(
                        id: id,
                        path: patch.file.path,
                        title: "Tables",
                        blocks: PullTableExample.blocks(side),
                    ),
                    source: "",
                    links: [:],
                    assets: [:],
                )
            },
            asset: { _, _, _ in Data() },
        ))
        await reader.load(patch.file.id) { _ in patch }
        #expect(requested == [.old, .new])
        let section = try #require(reader.section(patch.file.id))
        let prose = try #require(section.prose)
        let heading = try #require(prose.passage(patch.lines[1], side: .new)?.table)
        #expect(heading.showsHeader)
        #expect(heading.headers.map { String($0.characters) } == [
            "Model state or action",
            "Production counterpart",
        ])
        let added = try #require(prose.passage(patch.lines[3], side: .new)?.table)
        #expect(!added.showsHeader)
        #expect(added.cells.first?.runs.first?.inlinePresentationIntent == .code)
        let divider = try #require(prose.passage(patch.lines[5], side: .new)?.table)
        #expect(divider.showsHeader && divider.isDivider)
        #expect(divider.headers.count == 5)
        let before = try #require(prose.passage(patch.lines[6], side: .old)?.table)
        let after = try #require(prose.passage(patch.lines[7], side: .new)?.table)
        #expect(String(before.cells[3].characters) == "96 / 56")
        #expect(String(after.cells[3].characters) == "100 / 60")
        reader.setSplit(true)
        let pair = try #require(section.projection?.rows.last)
        #expect(pair.before == patch.lines[6])
        #expect(pair.after == patch.lines[7])
        reader.toggleSource(patch.file.id)
        #expect(!reader.showsProse(patch.file.id))
        #expect(section.projection?.rows.last?.id == pair.id)
    }

    @Test func clippedTablesNeverGuessFromTheOtherSideOrFromUnrelatedText() async throws {
        let patch = PullTableExample.patch
        let reader = PullReader(PullTableExample.review, documents: .init(
            page: { _, side in
                if side == .old {
                    throw URLError(.notConnectedToInternet)
                }
                return PullMarkdown(
                    page: .init(
                        id: "guide",
                        path: patch.file.path,
                        title: "Different wording",
                        blocks: PullTableExample.blocks(.old),
                    ),
                    source: "",
                    links: [:],
                    assets: [:],
                )
            },
            asset: { _, _, _ in Data() },
        ))
        let prepared = await reader.prepare(patch)
        let prose = try #require(prepared.prose)
        #expect(prose.passage(patch.lines[2], side: .old) == nil)
        #expect(prose.passage(patch.lines[3], side: .new) == nil)
        #expect(prose.passage(patch.lines[7], side: .new) == nil)
    }

    @Test func aCompleteTableUsesOnlyThePatchAndPreservesAlignmentEdits() async throws {
        let lines: [PullLine] = [
            .init(kind: .context, old: 1, new: 1, text: "| Name | Count |"),
            .init(kind: .deletion, old: 2, new: nil, text: "| --- | --- |"),
            .init(kind: .addition, old: nil, new: 2, text: "| --- | ---: |"),
            .init(kind: .context, old: 3, new: 3, text: "| Items | 5 |"),
        ]
        let reader = PullReader(MarkdownPatchExample.review, documents: .init(
            page: { _, _ in
                Issue.record("A complete table should not fetch a document")
                return MarkdownPatchExample.document
            },
            asset: { _, _, _ in Data() },
        ))
        let prepared = await reader.prepare(.init(
            file: MarkdownPatchExample.file,
            lines: lines,
            issue: nil,
        ))
        let prose = try #require(prepared.prose)
        #expect(prose.passage(lines[1], side: .old) == nil)
        #expect(prose.passage(lines[2], side: .new) == nil)
        #expect(prose.passage(lines[3], side: .new)?.table?.cells.count == 2)
    }

    @Test func windowsLineEndingsAndOptionalOuterPipesKeepTheOriginalRows() throws {
        let block = ReviewBlock(
            id: "commands",
            kind: .table,
            source: "Command | Count\n--- | ---\n`retry` | 3 |\n| `drop` | 2 |",
            line: 4,
            endLine: 7,
        )
        let lines: [PullLine] = [
            .init(kind: .addition, old: nil, new: 6, text: "`retry` | 3 |\r"),
            .init(kind: .addition, old: nil, new: 7, text: "| `drop` | 2 |\r"),
        ]
        let prose = try #require(PullProse(
            .init(file: MarkdownPatchExample.file, lines: lines, issue: nil),
            repository: "sample/Books",
            mergeBase: "old",
            head: "new",
            tables: [.new: [block]],
        ))
        for line in lines {
            let passage = try #require(prose.passage(line, side: .new))
            #expect(passage.table?.cells.count == 2)
            #expect(passage.table?.cells.first?.runs.first?.inlinePresentationIntent == .code)
            #expect(String(passage.text.characters) == line.text)
        }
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
