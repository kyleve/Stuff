import Foundation
import MrReviewAPI

/// A Git hunk can begin after its table heading, or even inside a code fence.
/// Ask the same pinned document used by Read about those gaps only.
struct PullTableContext {
    @concurrent static func blocks(
        in patch: PullPatch,
        side: PullSide,
        using service: PullDocumentService?,
    ) async -> [ReviewBlock]? {
        guard let service, patch.file[side]?.readingFormat == .markdown else { return nil }
        var previous = 0
        for line in patch.lines {
            guard let number = side == .old ? line.old : line.new else { continue }
            if number != previous + 1, line.text.contains("|") {
                guard !Task.isCancelled else { return nil }
                let document = try? await service.documentForTable(patch.file.id, side: side)
                return document?.page.blocks.filter { $0.kind == .table }
            }
            previous = number
        }
        return nil
    }

    struct Header {
        let number: Int
        let cells: [AttributedString]

        init?(number: Int, source: String, format: (String) -> AttributedString) {
            // Avoid creating thousands of SwiftUI columns for generated pipe text.
            let titles = markdownTableCells(source)
            guard titles.count <= 32 else { return nil }
            self.number = number
            cells = titles.map(format)
        }
    }

    struct Row {
        let header: Header
        let startsExcerpt: Bool
    }

    private var rows: [Int: Row] = [:]

    subscript(number: Int) -> Row? {
        rows[number]
    }

    /// Check both line and source. A missing document (for example, offline)
    /// leaves only complete tables in the patch itself eligible for formatting.
    init(
        blocks: [ReviewBlock]?,
        lines: [PullLine],
        candidates eligible: IndexSet,
        side: PullSide,
        format: (String) -> AttributedString,
    ) {
        var candidates = [Int: String]()
        for line in lines {
            guard let number = side == .old ? line.old : line.new,
                  eligible.contains(number) else { continue }
            candidates[number] = line.text
        }
        guard let blocks else {
            scan(candidates, numbers: eligible, format: format)
            return
        }
        for block in blocks {
            guard block.endLine > block.line,
                  eligible.intersects(integersIn: block.line ... block.endLine)
            else { continue }
            let source = block.source.components(separatedBy: "\n")
            guard let first = source.first, source.count >= 2,
                  source.count == block.endLine - block.line + 1,
                  let header = Header(number: block.line, source: first, format: format)
            else { continue }
            for (index, text) in source.enumerated() {
                let number = block.line + index
                guard let candidate = candidates[number],
                      candidate == text || candidate == text + "\r" else { continue }
                rows[number] = Row(
                    header: header,
                    startsExcerpt: index > 0 && rows[number - 1] == nil,
                )
            }
        }
    }

    private mutating func scan(
        _ candidates: [Int: String],
        numbers: IndexSet,
        format: (String) -> AttributedString,
    ) {
        for range in numbers.rangeView {
            var current: Header?
            for number in range {
                guard let source = candidates[number] else { continue }
                if current == nil, let previous = candidates[number - 1], source.contains("-"),
                   source.allSatisfy({ $0.isWhitespace || "|:-".contains($0) }),
                   case .table? = ReviewMarkdown(previous + "\n" + source).blocks.first,
                   let header = Header(number: number - 1, source: previous, format: format)
                {
                    current = header
                    rows[number - 1] = Row(header: header, startsExcerpt: false)
                }
                if let current {
                    rows[number] = Row(header: current, startsExcerpt: false)
                }
            }
        }
    }
}

extension PullDocumentService {
    fileprivate func documentForTable(_ id: String, side: PullSide) async throws -> PullMarkdown {
        try await page(id, side)
    }
}
