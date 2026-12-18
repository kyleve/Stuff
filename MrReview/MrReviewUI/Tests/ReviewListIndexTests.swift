import Foundation
import MrReviewAPI
@testable import MrReviewUI
import Testing

@MainActor
struct ReviewListIndexTests {
    @Test func onlyRecognizedConventionalPrefixesMoveOutOfTheTitle() {
        let subject = ReviewSubject("feat(Library)!: Keep one copy")
        #expect(subject.title == "Keep one copy")
        #expect(subject.kind == "Feature!")
        #expect(subject.scope == "Library")

        for title in ["Keep one copy", "note(Library): Keep one copy", "fix:missing space"] {
            let plain = ReviewSubject(title)
            #expect(plain.title == title)
            #expect(plain.kind == "PR")
            #expect(plain.scope == nil)
        }
    }

    @Test func primaryChangePrefersCodeThenTheLargestChangeOutsideHistory() {
        let code = PullChangeCount(category: "App code", files: 1, additions: 3, deletions: 0)
        let tests = PullChangeCount(category: "Tests", files: 2, additions: 8, deletions: 48)
        let plans = PullChangeCount(category: "Plans", files: 4, additions: 45, deletions: 0)
        let history = PullChangeCount(
            category: "Plan revision history",
            files: 12,
            additions: 900,
            deletions: 0,
        )
        let total = PullChangeCount(category: "Total", files: 19, additions: 956, deletions: 48)
        func primary(_ rows: [PullChangeCount]) -> PullChangeCount {
            PullChangeCounts(categories: rows, total: total).primary
        }
        #expect(primary([tests, code]) == code)
        #expect(primary([history, plans, tests]) == tests)
        #expect(primary([history]) == history)
        #expect(primary([]) == total)
    }

    @Test func breakdownCombinesOnlyTheReportedSnapshotActions() {
        let code = row("App code", 2, additions: 40)
        let metadata = row("Snapshots metadata", 1, deletions: 3)
        let total = row("Total", 26, additions: 40, deletions: 3, binary: 23)
        let breakdown = ChangeBreakdown(.init(categories: [
            code,
            row("Snapshots added", 9, binary: 9),
            metadata,
            row("Snapshots changed", 14, binary: 14),
        ], total: total))
        #expect(breakdown.rows == [code, row("Snapshots", 23, binary: 23), metadata])
        #expect(breakdown.total == total)
        #expect(breakdown.note ==
            "14 snapshots changed and 9 were added. Line counts cover text files only.")
    }

    @Test func mixedSnapshotsKeepTextChangesAndUnknownBinaryCounts() {
        for binary: Int? in [1, nil] {
            let breakdown = ChangeBreakdown(.init(categories: [
                row("Snapshots removed", 1, deletions: 10),
                row("Snapshots changed", 2, additions: 6, deletions: 3, binary: binary),
            ], total: row("Total", 3, additions: 6, deletions: 13, binary: binary)))
            #expect(breakdown.rows == [
                row("Snapshots", 3, additions: 6, deletions: 13, binary: binary),
            ])
            #expect(breakdown.note.contains("2 snapshots changed and 1 was removed"))
        }
    }

    @Test func breakdownPreservesTheSourceWhenThereIsNoSnapshotSummary() {
        let assets = row("Resources", 2, additions: 10, binary: 1)
        let report = ChangeBreakdown(.init(
            categories: [assets],
            total: row("Total", 2, additions: 10, binary: 1),
        ))
        #expect(report.note.contains("PR description"))
        #expect(report.note.contains("1 binary file."))
        let fallback = ChangeBreakdown(.init(
            categories: [],
            total: row("Total", 2, additions: 10, binary: nil),
        ))
        #expect(fallback.note.contains("GitHub totals"))
    }

    @Test func overflowingSnapshotCountsKeepTheSeparateSourceRows() {
        let rows = [row("Snapshots changed", .max), row("Snapshots added", 1)]
        let breakdown = ChangeBreakdown(.init(categories: rows, total: row("Total", .max)))
        #expect(breakdown.rows == rows)
    }

    private func row(
        _ category: String,
        _ files: Int,
        additions: Int = 0,
        deletions: Int = 0,
        binary: Int? = 0,
    ) -> PullChangeCount {
        PullChangeCount(
            category: category,
            files: files,
            additions: additions,
            deletions: deletions,
            binary: binary,
        )
    }

    @Test func searchIncludesTheOriginalSubjectAndPreviewDetails() throws {
        let index = InboxExample.index
        let info = try #require(index[InboxExample.preview(.focus).identity])
        for query in ["fix(network)", "Guides #33", "App code", "FIRST RECEIPT", "stack 2 of 2"] {
            #expect(info.matches(query))
        }
        #expect(!info.matches("unrelated"))
        let plan = try #require(index[.plan("downloads")])
        #expect(plan.matches("arrives twice"))
        let matches = InboxExample.plans.filter { $0.matchesLibraryQuery("arrives twice") }
        #expect(matches.map(\.id) == ["downloads"])
    }

    @Test func aPartialStackCannotBorrowMembersFromAnotherRegistration() throws {
        let listing = try #require(InboxExample.listings.first {
            $0.repository.registration == InboxExample.registration
        })
        let pull = try #require(listing.pulls.first { $0.id.number == 33 })
        let previous = PullRepository(
            id: listing.repository.id,
            name: listing.repository.name,
            account: listing.repository.account,
            registration: UUID(),
        )
        let partial = PullListing(
            repository: previous,
            pulls: [pull],
            issue: nil,
            details: [33: PullListDetails(stack: [32, 33], focus: ["Earlier question"])],
        )
        let index = ReviewListIndex(listings: [partial, listing], plans: [])
        let current = try #require(index[.pull(pull.id, listing.repository.registration)])
        let old = try #require(index[.pull(pull.id, previous.registration)])
        #expect(current.stack.map(\.id.number) == [32, 33])
        #expect(!current.matches("Earlier question"))
        #expect(old.matches("Earlier question"))
        #expect(old.stack.isEmpty)
        #expect(old.stackLabel == nil)
    }
}
