import Foundation
import MrReviewAPI

/// Never shorten an explanation. Fit complete encoded entries in each page,
/// including JSON escaping, and resume after a stable ID in the same timeline.
struct HistoryPage: Sendable {
    let bytes: Data
    let next: String?

    init(_ history: [ReviewRevision], after: String?, byteLimit: Int = 24 * 1024 * 1024) throws {
        let start: Int
        if let after {
            guard let index = history.firstIndex(where: { $0.id == after })
            else { throw Access.stale }
            start = index + 1
        } else {
            start = 0
        }
        let encoder = JSONEncoder()
        var result = Data("[".utf8)
        var end = start
        for entry in history.dropFirst(start).prefix(64) {
            let data = try encoder.encode(entry)
            let separator = end == start ? 0 : 1
            guard result.count + separator + data.count + 1 <= byteLimit else {
                guard end > start else { throw Access.unsupported }
                break
            }
            if separator > 0 {
                result.append(UInt8(ascii: ","))
            }
            result.append(data)
            end += 1
        }
        result.append(UInt8(ascii: "]"))
        bytes = result
        next = end < history.endIndex ? history[end - 1].id : nil
    }
}
