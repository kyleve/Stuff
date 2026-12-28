import Foundation
import MrReviewAPI
import MrReviewDocuments
import Testing

private let countsHeader = """
## Change counts

| Category | Files | Lines added | Lines deleted | Binary files |
| --- | ---: | ---: | ---: | ---: |
"""

private let validCounts = """
\(countsHeader)
| App code | 3 | 1,234 | 12 | 0 |
| Snapshots changed | 2 | 0 | 0 | 2 |
| **Total** | 5 | 1,234 | 12 | 2 |
"""

@Test func listingReadsTheGeneratedTableInOrderAndPreservesBinaryCounts() throws {
    let body = """
    <!-- PR template -->

    \(validCounts)

    ## Summary

    An overview.
    """
    for text in [body, body.replacingOccurrences(of: "\n", with: "\r\n")] {
        let counts = try #require(PullDescription(text).changeCounts)
        #expect(counts.categories.map(\.category) == ["App code", "Snapshots changed"])
        #expect(counts.categories.last?.binary == 2)
        #expect(counts.total == PullChangeCount(
            category: "Total",
            files: 5,
            additions: 1234,
            deletions: 12,
            binary: 2,
        ))
    }
    let empty = PullDescription("\(countsHeader)\n| **Total** | 0 | 0 | 0 | 0 |")
    #expect(empty.changeCounts?.total.files == 0)
}

@Test func netLinesAndToolBreakdownsPreserveReviewSize() throws {
    let indent = String(repeating: "&nbsp;", count: 4)
    let table = """
    ## Change counts

    | Category | Files | Lines added | Lines deleted | Net lines | Binary files |
    | --- | ---: | ---: | ---: | ---: | ---: |
    | Tooling | 3 | 1,251 | 1,251 | 0 | 1 |
    | \(indent)CI | 1 | 1,250 | 16 | +1,234 | 0 |
    | \(indent)pr-change-counts | 2 | 1 | 1,235 | -1,234 | 1 |
    | **Total** | 3 | 1,251 | 1,251 | 0 | 1 |
    """
    let counts = try #require(PullDescription(table).changeCounts)
    #expect(counts.categories.map(\.category) == ["Tooling"])
    #expect(counts.total.files == 3)
    #expect(counts.total.additions == 1251)
    #expect(counts.total.deletions == 1251)
    #expect(counts.total.binary == 1)
    for invalid in ["1,234", "-1,234", "+1,235", "+12,34"] {
        let broken = table.replacingOccurrences(of: "+1,234", with: invalid)
        #expect(PullDescription(broken).changeCounts == nil)
    }
}

@Test func anExplanatoryNoteAfterTheTableKeepsTheCategoryBreakdown() throws {
    let body = PullDescription("""
    \(countsHeader)
    | App code | 299 | 46,732 | 17 | 0 |
    | Plan revision history | 198 | 41,374 | 0 | 0 |
    | Tests | 126 | 25,385 | 43 | 0 |
    | Tooling | 126 | 22,759 | 74 | 0 |
    | Plans | 33 | 2,829 | 521 | 0 |
    | Configuration | 29 | 2,118 | 76 | 0 |
    | Markdown | 46 | 1,940 | 23 | 0 |
    | Resources | 35 | 1,785 | 0 | 6 |
    | Other | 7 | 155 | 0 | 0 |
    | Snapshots added | 54 | 0 | 0 | 54 |
    | **Total** | 953 | 145,077 | 754 | 60 |

    The Plans row covers current plan material. Plan revision history counts the saved copies, \
    inventories and change notes for named revisions.

    ## Summary
    """)
    let counts = try #require(body.changeCounts)
    #expect(counts.categories.count == 10)
    #expect(counts.categories.first?.additions == 46732)
    #expect(counts.total.files == 953)
    #expect(counts.total.binary == 60)
}

@Test func ambiguousOrExampleTablesCannotSupplyListingCounts() {
    for text in [
        "~~~\n\(validCounts)\n~~~",
        "<!--\n\(validCounts)\n-->",
        validCounts.replacingOccurrences(of: "## Change counts", with: "### Change counts"),
        validCounts.replacingOccurrences(of: "Lines added", with: "Lines removed"),
        "\(validCounts)\n\n\(validCounts)",
        "\(validCounts)\n\n## Change counts",
        "\(validCounts)\n\n\(validCounts.dropFirst("## Change counts".count))",
    ] {
        #expect(PullDescription(text).changeCounts == nil)
    }
}

@Test func invalidCountsCannotOverrideTheListingFallback() {
    for rows in [
        "| Tests | 1 | 8 | 0 | 0 |",
        "| Tests | 1 | 8 | 0 | 0 |\n| Total | 1 | 9 | 0 | 0 |",
        "| A | 1 | 0 | 0 | 1 |\n| Total | 1 | 0 | 0 | 0 |",
        "| A | 1 | 0 | 0 | 0 |\n| a | 1 | 0 | 0 | 0 |\n| Total | 2 | 0 | 0 | 0 |",
        "| A | 1 | 0 | 0 | 0 | 9 |\n| Total | 1 | 0 | 0 | 0 |",
        "| A | 1 | 0 | 0 |\n| Total | 1 | 0 | 0 | 0 |",
        "| A | 1 | 0 | 0 | 2 |\n| Total | 1 | 0 | 0 | 2 |",
        "| A | 1 | 4 | 0 | 1 |\n| Total | 1 | 4 | 0 | 1 |",
        "| A | 0 | 2 | 0 | 0 |\n| Total | 0 | 2 | 0 | 0 |",
    ] {
        #expect(PullDescription("\(countsHeader)\n\(rows)").changeCounts == nil)
    }
    for number in ["+1234", "-1", "12,34", "1,23,4", "1.234", "9223372036854775808"] {
        let body = validCounts.replacingOccurrences(of: "1,234", with: number)
        #expect(PullDescription(body).changeCounts == nil)
    }
}

@Test func focusPreviewCountsAuthoredReasonsAndOmitsMarkupAndExamples() {
    let body = PullDescription("""
    ~~~
    ## Review focus
    False
    ~~~

    ## Review focus

    - Check [before](https://example.com/old) and [after](https://example.com/new).
    - Check before and after.
    - **Restore** `Retry.swift` on
      reconnect. ![screenshot](https://example.com/image.png)
    - <https://example.com/image.png>
    - ![example](https://example.com/image.png)

    1. *Compare* results.
       - More detail

    Read the final paragraph.

    > Quoted example

    ~~~
    More code
    ~~~

    <!-- Hidden -->

    ## Testing
    - Omit
    """)
    #expect(body.focusCount == 4)
    #expect(body.focusAreas == [
        "Check before and after.",
        "Restore Retry.swift on reconnect.",
        "Compare results.",
        "Read the final paragraph.",
    ])
}

@Test func focusPreviewKeepsTheDistinctCountBeyondTheTextBudget() {
    let long = String(repeating: "界", count: 200)
    let rows = (1 ... 14).map { "- Item \($0) \(long)" }.joined(separator: "\n")
    let body = PullDescription("## Review focus\n- Item 1 \(long) extra\n\(rows)\n\(rows)")
    #expect(body.focusCount == 15)
    #expect(Set(body.focusAreas).count == 8)
    #expect(body.focusAreas.count == 8)
    #expect(body.focusAreas.allSatisfy {
        $0.utf8.count <= 160 && $0.hasSuffix("…") && !$0.contains("�")
    })
}

@Test func frameworkBreakdownsExplainTheParentWithoutInflatingTotals() throws {
    let indent = String(repeating: "&nbsp;", count: 4)
    let body = """
    \(countsHeader)
    | App code | 2 | 5 | 20 | 0 |
    | \(indent)Reader\\_UI | 1 | 2 | 12 | 0 |
    | \(indent)Other | 1 | 3 | 8 | 0 |
    | Tests | 4 | 18 | 1 | 1 |
    | \(indent)Reader\\_UI | 2 | 14 | 1 | 1 |
    | \(indent)Flyover Web | 2 | 4 | 0 | 0 |
    | **Total** | 6 | 23 | 21 | 1 |
    """
    let counts = try #require(PullDescription(body).changeCounts)
    #expect(counts.categories.map(\.category) == ["App code", "Tests"])
    #expect(counts.total.files == 6)
    let distinct = body.replacingOccurrences(of: "Reader\\_UI", with: "Café")
        .replacingOccurrences(of: "Other", with: "Cafe\u{301}")
    #expect(PullDescription(distinct).changeCounts?.total.files == 6)
    for invalid in [
        body.replacingOccurrences(of: "App code", with: "Plans"),
        body.replacingOccurrences(of: "3 | 8", with: "3 | 9"),
        body.replacingOccurrences(of: "Other", with: "Reader\\_UI"),
    ] {
        #expect(PullDescription(invalid).changeCounts == nil)
    }
}
