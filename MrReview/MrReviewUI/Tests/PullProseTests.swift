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
        let prose = try #require(PullProse(.init(
            file: MarkdownPatchExample.file,
            lines: lines,
            issue: nil,
        )))
        #expect(prose.passage(lines[2], side: .old) == nil)
        #expect(prose.passage(lines[2], side: .new)?.role == .heading(1))
        #expect(prose.passage(lines[3], side: .old)?.role == .heading(2))
    }

    @Test func destinationsRemainVisibleAndInert() {
        let text = PullProse
            .Passage(markdown: "[Read](a.md) or ![figure](https://example.com/b.png)").text
        #expect(String(text.characters) == "Read (a.md) or figure (https://example.com/b.png)")
        #expect(text.runs.allSatisfy { $0.link == nil && $0.imageURL == nil })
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
        let prose = try #require(PullProse(.init(file: file, lines: [line], issue: nil)))
        #expect(prose.passage(line, side: .old) == nil)
        let passage = try #require(prose.passage(line, side: .new))
        #expect(passage.role == .body)
        #expect(String(passage.text.characters) == line.text)
    }
}
