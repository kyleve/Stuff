import Foundation
import MrReviewAPI
@testable import MrReviewDocuments
import Testing

@Test func discoversOnlyWorkingPlansAndRetiresSwitchedBranches() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        #expect(try library.discover() == [fixture.name])
        try fixture.write("../2026-12-07-new/README.md", "# New")
        try fixture.write("../misc/README.md", "private")
        try fixture.write("review/versions/old/README.md", "old")
        #expect(try library.discover() == [fixture.name, "2026-12-07-new"])
        #expect(try fixture.read().inputs.count == 1)
        try fixture.git("symbolic-ref", "HEAD", "refs/heads/replacement")
        #expect(throws: DocumentError.self) { try library.read(series: fixture.name) }
        #expect(try PlanLibrary(root: fixture.root).checkoutIdentity != library.checkoutIdentity)
        #expect(throws: DocumentError.self) { try library.read(series: "../misc") }
    }
}

@Test func includesOnlyDeclaredInputsInReviewOrder() throws {
    try withCheckout { fixture in
        try fixture.write("README.md", """
        # Overview

        [Second](04a-second.md)
        [Notes](more/Notes.md)
        [Link](private.csv)
        [External](../other.md)

        ```markdown
        [example](absent.md)
        ```

        ## Review inputs
        - [Data](chart.csv)
        """)
        try fixture.write("04a-second.md", "![Map](more/map%20file.svg)")
        try fixture.write("01-first.md", "draft")
        try fixture.write("more/Notes.md", "[Again](../README.md)")
        try fixture.write("more/map file.svg", "<svg/>")
        try fixture.write("chart.csv", "units\n1")
        try fixture.write("private.csv", "private")
        try fixture.write("unused.md", "orphan")
        let before = try fixture.read()
        #expect(before.content.issues.isEmpty)
        #expect(before.content.pages.map(\.path) == [
            "README.md",
            "04a-second.md",
            "01-first.md",
            "more/Notes.md",
        ])
        #expect(Set(before.inputs.keys) == Set(before.content.pages.map(\.path) + [
            "more/map file.svg",
            "chart.csv",
        ]))
        #expect(before.content.assets.count == 2)
        #expect(before.content.assets.first { $0.path == "chart.csv" }?.source == "units\n1")
        #expect(before.content.assets.first { $0.path == "more/map file.svg" }?.source == "<svg/>")
        try fixture.write("unused.md", "unrelated edit")
        #expect(try fixture.read().content.digest == before.content.digest)
        try fixture.write("chart.csv", "units\n2")
        let changedData = try fixture.read()
        #expect(changedData.content.digest != before.content.digest)
        try fixture.write("more/Notes.md", "changed")
        let changedPage = try fixture.read()
        #expect(changedPage.content.digest != changedData.content.digest)
        #expect(changedPage.content.pages.map(\.id) == before.content.pages.map(\.id))
    }
}

@Test func placesFocusFromParsedMarkdownAndPreservesUnplacedRequests() throws {
    try withCheckout { fixture in
        try fixture.write("README.md", """
        # Read

        ## Review focus

        - [Timing](01-page.md#open-now) What happens offline?

          > Keep the saved guide.

        - [Entire section](01-page.md#open-now)
        - [Figure](flow.png)
        - [Absent](01-page.md#unknown)
        - This is prose.
        - [Ambiguous](01-page.md#open-now)

          > Again

        ```markdown
        - [Example](#read)
        ```
        """)
        try fixture.write("01-page.md", """
        # Page

        ## Open now?

        Keep the **saved** guide.

        ![Flow](flow.png)

        ### Subheading

        Again and again. Again.

        ## Next
        """)
        try fixture.write("flow.png", "bytes")
        let content = try fixture.read().content
        let page = try #require(content.pages.last)
        let focus = content.focus
        try #require(focus.count == 6)
        #expect(focus[0].pageID == page.id)
        #expect(focus[0].sourceLine == 5)
        #expect(focus[0].sourcePageID == content.pages.first?.id)
        #expect(focus[0].reason.contains("What happens offline?"))
        #expect(focus[0].blockIDs == [page.blocks[2].id])
        #expect(focus[1].blockIDs == page.blocks[1 ... 5].map(\.id))
        #expect(focus[2].blockIDs == [page.blocks[3].id])
        #expect(focus[3...].allSatisfy { $0.issue != nil && $0.blockIDs.isEmpty })
        try fixture.write("02-new.md", "![Again](flow.png)")
        #expect(try fixture.read().content.focus[2].issue != nil)
    }
}

@Test func preservesBlockSourceAndSynthesizesDiagramAssets() throws {
    try withCheckout { fixture in
        try fixture.write("README.md", """
        # Café

        First *line*
        with a second.

        | A | B |
        |---|---|
        | 1 | 2 |

        ```mermaid
        graph LR
        A --> B
        ```

        <script>alert(1)</script>
        """)
        let snapshot = try fixture.read()
        let page = try #require(snapshot.content.pages.first)
        #expect(page.blocks.map(\.kind) == [.heading, .paragraph, .table, .diagram, .raw])
        #expect(page.blocks[1].line == 3)
        #expect(page.blocks[1].endLine == 4)
        #expect(page.blocks[1].source == "First *line*\nwith a second.")
        #expect(page.blocks[3].source.hasSuffix("```"))
        let diagram = try #require(page.blocks[3].assetID)
        #expect(snapshot.assets[diagram] == Data("graph LR\nA --> B\n".utf8))
        #expect(snapshot.content.assets.first?.source == "graph LR\nA --> B\n")
        #expect(snapshot.inputs.count == 1)
    }
}

@Test func refreshDetectsRewritesAndUnstagedRemovalWithoutMixingSnapshots() throws {
    try withCheckout { fixture in
        try fixture.write("01-page.md", "initial")
        try fixture.git("add", ".")
        let library = try PlanLibrary(root: fixture.root)
        let first = try #require(library.scan()[fixture.name]?.content)
        #expect(try library.scan()[fixture.name]?.content == first)
        let file = fixture.series.appendingPathComponent("01-page.md")
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        let modified = try #require(attributes[.modificationDate] as? Date)
        try fixture.write("01-page.md", "updated")
        try FileManager.default.setAttributes(
            [.modificationDate: modified],
            ofItemAtPath: file.path,
        )
        let second = try #require(library.scan()[fixture.name]?.content)
        #expect(first.digest != second.digest)
        #expect(first.pages.last?.blocks.first?.source == "initial")
        try FileManager.default.removeItem(at: file)
        let removed = try #require(library.scan()[fixture.name]?.content)
        #expect(removed.pages.count == 1)
        #expect(removed.issues.isEmpty)
        try fixture.write("01-page.md", "updated")
        #expect(try library.scan()[fixture.name]?.content == second)
    }
}

@Test func rejectsRenamedDirectoriesAndBadPagesStayIsolated() throws {
    try withCheckout { fixture in
        let library = try PlanLibrary(root: fixture.root)
        let identity = try library.seriesIdentity(series: fixture.name)
        try FileManager.default.moveItem(
            at: fixture.series,
            to: fixture.root.appendingPathComponent("saved"),
        )
        try fixture.write("README.md", "Replacement")
        #expect(try library.seriesIdentity(series: fixture.name) != identity)
        try fixture.write("../2026-12-07-bad/README.md", "\0")
        let rows = try library.scan()
        #expect(rows[fixture.name]?.content != nil)
        #expect(rows["2026-12-07-bad"]?.issue != nil)
    }
}

@Test func boundsRepeatedFocusExpansionWithoutDisablingOtherPlans() throws {
    try withCheckout { fixture in
        // 256 short questions would expand to more than 65,536 block IDs.
        let questions = String(repeating: "- [Check](#scope)\n", count: 256)
        let paragraphs = String(repeating: "Text.\n\n", count: 256)
        try fixture.write(
            "README.md",
            "# Overview\n\n## Review focus\n\n" + questions + "\n## Scope\n\n" + paragraphs,
        )
        try fixture.write("../2026-12-07-other/README.md", "# Other")
        let listings = try PlanLibrary(root: fixture.root).scan()
        #expect(listings[fixture.name]?.issue?.contains("too many blocks") == true)
        #expect(listings["2026-12-07-other"]?.content != nil)
    }
}

@Test func malformedFocusKeepsOnlyItsOwnSource() throws {
    try withCheckout { fixture in
        try fixture.write(
            "README.md",
            "# Plan\n\n## Review focus\n\n- > First question\n- > Other question\n",
        )
        let notes = try fixture.read().content.focus
        #expect(notes.count == 2)
        #expect(notes[0].reason.contains("First question"))
        #expect(!notes[0].reason.contains("Other question"))
        #expect(notes.allSatisfy { $0.issue != nil })
    }
}

@Test func canonicallyEquivalentIgnoredPathIsNeverOpened() throws {
    let listed = "caf\u{00e9}.md"
    let snapshot = try SeriesMap.read(paths: ["README.md", listed]) { path, _ in
        #expect(path == "README.md")
        return Data("[Other](cafe%CC%81.md)".utf8)
    }
    #expect(snapshot.inputs.count == 1)
    #expect(!snapshot.content.issues.isEmpty)
}

@Test func boundsOptionalSourceAcrossEscapedAssetsWithoutLosingInputs() throws {
    try withCheckout { fixture in
        try fixture.write("README.md", """
        # Chart

        ## Review inputs

        - [One](one.csv)
        - [Two](two.csv)
        - [Quoted](quoted.csv)
        - [More quotes](more.csv)
        - [Small](small.txt)
        """)
        let large = String(repeating: "1", count: 13 * 1024 * 1024)
        try fixture.write("one.csv", large)
        try fixture.write("two.csv", large)
        let quoted = String(repeating: "\"", count: 1_100_000)
        try fixture.write("quoted.csv", quoted)
        try fixture.write("more.csv", quoted)
        try fixture.write("small.txt", "Still fits")
        let snapshot = try fixture.read()
        #expect(snapshot.inputs.count == 6)
        #expect(snapshot.content.issues.isEmpty)
        #expect(snapshot.content.assets.compactMap { $0.source == nil ? nil : $0.path } == [
            "quoted.csv",
            "small.txt",
        ])
        #expect(try JSONEncoder().encode(snapshot.content).count < 4 * 1024 * 1024)
    }
}
