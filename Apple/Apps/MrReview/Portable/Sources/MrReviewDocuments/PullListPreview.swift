import Foundation
import Markdown
import MrReviewAPI

extension PullChangeCounts {
    /// Require the generated table's exact columns. Markdown fills short rows
    /// and silently discards extra cells, so check the original rows too.
    init?(table: Table, source: String) {
        // Allow room beyond today's categories while bounding each listing entry.
        let maximumCategories = 24
        let maximumCategoryBytes = 64
        let indent = String(repeating: "&nbsp;", count: 4)
        guard table.body.childCount <= 512,
              let start = table.range?.lowerBound.line, start > 0 else { return nil }
        let lines = source.split(omittingEmptySubsequences: false) {
            $0 == "\n" || $0 == "\r" || $0 == "\r\n"
        }.dropFirst(start - 1).prefix(table.body.childCount + 2)
        guard let header = lines.first else { return nil }
        let columns = Self.cells(header)
        let counts = ["Category", "Files", "Lines added", "Lines deleted"]
        // Open PRs keep the table that was generated when they were written.
        let hasNetLines = columns == counts + ["Net lines", "Binary files"]
        guard hasNetLines || columns == counts + ["Binary files"] else { return nil }

        var rows = [PullChangeCount]()
        var names = Set<String>()
        var children = [PullChangeCount]()
        var childNames = Set<Data>()
        for line in lines.dropFirst(2) {
            let cells = Self.cells(line)
            guard cells.count == columns.count,
                  let files = Self.number(cells[1]),
                  let additions = Self.number(cells[2]),
                  let deletions = Self.number(cells[3]),
                  !hasNetLines || Self.matchesNet(cells[4], expected: additions - deletions),
                  let binary = Self.number(cells[columns.count - 1]),
                  binary <= files,
                  binary < files || (additions == 0 && deletions == 0)
            else { return nil }
            let category = cells[0] == "**Total**" ? "Total" : cells[0]
            // Indented rows explain their parent. Counting them again would
            // double the apparent review size and reject the generated total.
            if category.hasPrefix(indent) {
                let name = String(category.dropFirst(indent.count))
                guard let parent = rows.last,
                      ["Tests", "App code", "Tooling"].contains(parent.category),
                      files > 0, !name.isEmpty,
                      !name.contains("&"), childNames.insert(Data(name.utf8)).inserted
                else { return nil }
                children.append(PullChangeCount(
                    category: name,
                    files: files,
                    additions: additions,
                    deletions: deletions,
                    binary: binary,
                ))
                continue
            }
            if !children.isEmpty {
                guard let parent = rows.last,
                      Self.matches(parent, children: children) else { return nil }
                children.removeAll(keepingCapacity: true)
                childNames.removeAll(keepingCapacity: true)
            }
            guard rows.count <= maximumCategories, category.utf8.count <= maximumCategoryBytes,
                  category.wholeMatch(of: /[A-Za-z0-9][A-Za-z0-9 .+&()_-]*/) != nil,
                  names.insert(category.lowercased()).inserted else { return nil }
            rows.append(PullChangeCount(
                category: category,
                files: files,
                additions: additions,
                deletions: deletions,
                binary: binary,
            ))
        }
        guard children.isEmpty, let total = rows.popLast(), total.category == "Total",
              rows.allSatisfy({ $0.files > 0 }),
              Self.matches(total, children: rows) else { return nil }
        self.init(categories: rows, total: total)
    }

    private static func matches(_ total: PullChangeCount, children: [PullChangeCount]) -> Bool {
        total.files == children.reduce(0) { $0 + $1.files } &&
            total.additions == children.reduce(0) { $0 + $1.additions } &&
            total.deletions == children.reduce(0) { $0 + $1.deletions } &&
            total.binary == children.reduce(0) { $0 + ($1.binary ?? 0) }
    }

    private static func cells(_ line: Substring) -> [String] {
        var fields = line.split(separator: "|", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
        if fields.first == "" {
            fields.removeFirst()
        }
        if fields.last == "" {
            fields.removeLast()
        }
        return fields
    }

    private static func matchesNet(_ cell: String, expected: Int) -> Bool {
        if expected == 0 {
            return cell == "0"
        }
        guard cell.first == (expected > 0 ? "+" : "-") else { return false }
        return number(String(cell.dropFirst())) == abs(expected)
    }

    private static func number(_ value: String) -> Int? {
        // Bound untrusted counts so even a full table of maximum values
        // can be summed safely on the 64-bit service.
        guard value.utf8.count <= 13,
              value.wholeMatch(of: /0|[1-9][0-9]*|[1-9][0-9]{0,2}(?:,[0-9]{3})+/) != nil,
              let count = Int32(value.replacingOccurrences(of: ",", with: ""))
        else { return nil }
        return Int(count)
    }
}

/// Count authored reasons once, even if one reason links to several files.
struct PullFocusPreview {
    let areas: [String]
    let count: Int

    init(_ nodes: [any Markup]) {
        // Limit how much prose a single PR can add to the catalog response.
        let maximumAreas = 8
        var seen = Set<String>()
        var areas = [String]()
        for node in nodes {
            let lead = node is ListItem ? node.child(at: 0) : node
            guard let paragraph = lead as? Paragraph else { continue }
            let reason = Self.text(paragraph)
            guard !reason.isEmpty, seen.insert(reason).inserted else { continue }
            if areas.count < maximumAreas {
                let title = Self.abbreviate(reason)
                if !areas.contains(title) {
                    areas.append(title)
                }
            }
        }
        self.areas = areas
        count = seen.count
    }

    private static func text(_ paragraph: Paragraph) -> String {
        var pending = Array(paragraph.children.reversed())
        var text = ""
        while let node = pending.popLast() {
            switch node {
                case let literal as Text: text += literal.string
                case let code as InlineCode: text += code.code
                case is Link, is Strong, is Emphasis:
                    pending.append(contentsOf: node.children.reversed())
                default: text += " "
            }
        }
        let words = text.split(whereSeparator: \.isWhitespace).filter {
            !$0.contains("://") && !$0.lowercased().hasPrefix("www.")
        }
        let title = words.joined(separator: " ").components(separatedBy: .controlCharacters)
            .joined()
        return title.contains(where: { $0.isLetter || $0.isNumber }) ? title : ""
    }

    private static func abbreviate(_ text: String) -> String {
        let maximumBytes = 160
        guard text.utf8.count > maximumBytes else { return text }
        var result = ""
        for character in text {
            guard result.utf8.count + character.utf8.count <= maximumBytes - "…".utf8.count
            else { break }
            result.append(character)
        }
        return result + "…"
    }
}
