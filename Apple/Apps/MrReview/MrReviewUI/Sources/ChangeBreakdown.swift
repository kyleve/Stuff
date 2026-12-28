import Foundation
import MrReviewAPI

struct ChangeBreakdown {
    let rows: [PullChangeCount]
    let total: PullChangeCount
    let note: String

    private static let actions = ["changed", "added", "removed"]

    init(_ counts: PullChangeCounts) {
        total = counts.total
        let categories = counts.categories
        let names = Self.actions.map { "Snapshots \($0)" }
        let snapshots = categories.filter { names.contains($0.category) }
        // Keep the original rows if merging would lose information or collide
        // with an existing category in the author's table.
        guard let first = categories.firstIndex(where: { names.contains($0.category) }),
              !categories.contains(where: { $0.category == "Snapshots" }),
              Set(snapshots.map(\.category)).count == snapshots.count,
              let files = Self.sum(snapshots, { $0.files }),
              let additions = Self.sum(snapshots, { $0.additions }),
              let deletions = Self.sum(snapshots, { $0.deletions })
        else {
            rows = categories
            note = Self.sourceNote(counts)
            return
        }

        var grouped = categories.filter { !names.contains($0.category) }
        grouped.insert(PullChangeCount(
            category: "Snapshots",
            files: files,
            additions: additions,
            deletions: deletions,
            binary: Self.sum(snapshots, \.binary),
        ), at: first)
        rows = grouped
        note = Self.snapshotNote(snapshots)
    }

    /// A single unknown binary count leaves the whole group's count unknown.
    private static func sum(
        _ rows: [PullChangeCount],
        _ value: (PullChangeCount) -> Int?,
    ) -> Int? {
        var total = 0
        for row in rows {
            guard let count = value(row), count >= 0, count <= Int.max - total else { return nil }
            total += count
        }
        return total
    }

    private static func snapshotNote(_ snapshots: [PullChangeCount]) -> String {
        var parts = [String]()
        for action in actions {
            guard let row = snapshots.first(where: { $0.category == "Snapshots \(action)" })
            else { continue }
            var part = row.files.formatted()
            if parts.isEmpty {
                part += row.files == 1 ? " snapshot" : " snapshots"
            }
            if action != "changed" {
                part += row.files == 1 ? " was" : " were"
            }
            parts.append("\(part) \(action)")
        }
        let changes = parts.formatted(.list(type: .and).locale(Locale(identifier: "en")))
        return "\(changes). Line counts cover text files only."
    }

    private static func sourceNote(_ counts: PullChangeCounts) -> String {
        if counts.categories.isEmpty, counts.total.binary == nil {
            return "GitHub totals for this pull request. No category breakdown is available."
        }
        guard let binary = counts.total.binary, binary > 0 else {
            return "Reported in the pull request description."
        }
        let files = binary == 1 ? "1 binary file" : "\(binary.formatted()) binary files"
        return "The PR description includes \(files). Line counts cover text files only."
    }
}
