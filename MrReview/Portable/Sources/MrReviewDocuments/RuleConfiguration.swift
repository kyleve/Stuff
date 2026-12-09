import Foundation
import MrReviewAPI

/// A deliberately small TOML schema. Unknown syntax invalidates this file
/// instead of applying just the assignments before the first error.
struct RuleConfiguration {
    struct Rule {
        let source: PullRuleMatch
        let path: RulePattern?
        let content: RulePattern?
    }

    let rules: [Rule]

    init(path: String, data: Data, budget: RuleBudget) throws {
        guard data.count <= 65536 else { throw RuleFailure("\(path) exceeds 64 KiB.") }
        guard String(data: data, encoding: .utf8) != nil
        else { throw RuleFailure("\(path) needs UTF-8 text.") }
        var table = Table()
        var names = Set<String>()
        var result = [Rule]()
        var tables = [Table]()
        for (offset, bytes) in data.split(separator: 10, omittingEmptySubsequences: false)
            .enumerated()
        {
            let line = offset + 1
            do {
                try budget.spend()
                var scanner = Scanner(input: Array(bytes))
                if scanner.input.last == 13 {
                    guard bytes.endIndex < data.endIndex
                    else { throw RuleFailure("Unexpected carriage return.") }
                    scanner.input.removeLast()
                }
                guard scanner.input.allSatisfy({ $0 == 9 || ($0 >= 32 && $0 != 127) }) else {
                    throw RuleFailure("Unexpected control character.")
                }
                scanner.space()
                if scanner.finished {
                    continue
                }
                if scanner.eat("[[") {
                    scanner.space()
                    guard scanner.eat("rules") else { throw RuleFailure("Expected [[rules]].") }
                    scanner.space()
                    guard scanner.eat("]]") else { throw RuleFailure("Expected [[rules]].") }
                    try scanner.finish()
                    tables.append(table)
                    guard tables.count <= 256 else { throw RuleFailure("More than 256 rules.") }
                    table = Table(header: line)
                } else {
                    let key = try scanner.key()
                    guard table.keys.insert(key).inserted
                    else { throw RuleFailure("Repeated \(key).") }
                    switch (table.header != nil, key) {
                        case (false, "version"):
                            guard scanner.eat("1")
                            else { throw RuleFailure("Only version 1 is supported.") }
                        case (_, "criticality"):
                            guard let value = try PullCriticality(rawValue: scanner.string()) else {
                                throw RuleFailure(
                                    "Unknown criticality. Choose critical, regular, skim or unimportant.",
                                )
                            }
                            table.level = value
                            table.levelLine = line
                        case (true, "name"):
                            let name = try scanner.string()
                            guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            else {
                                throw RuleFailure("Give the rule a name.")
                            }
                            table.name = name
                        case (true, "reason"): table.reason = try scanner.string()
                        case (true, "path"): table.path = try RulePattern(
                                scanner.string(),
                                budget: budget,
                            )
                        case (true, "content"): table.content = try RulePattern(
                                scanner.string(),
                                budget: budget,
                            )
                        default: throw RuleFailure("Unsupported field \(key).")
                    }
                    try scanner.finish()
                }
            } catch {
                throw RuleFailure("\(path):\(line) \(error)")
            }
        }
        tables.append(table)
        for table in tables {
            do {
                if let rule = try table.rule(path: path, names: &names) {
                    result.append(rule)
                }
            } catch {
                throw RuleFailure("\(path):\(table.header ?? 1) \(error)")
            }
        }
        rules = result
    }
}

private struct Table {
    var header: Int?
    var keys = Set<String>()
    var level: PullCriticality?
    var levelLine = 1
    var name: String?
    var reason: String?
    var path: RulePattern?
    var content: RulePattern?

    func rule(path config: String, names: inout Set<String>) throws -> RuleConfiguration.Rule? {
        if header != nil {
            guard let name, level != nil, path != nil || content != nil else {
                throw RuleFailure(
                    "Each rule needs a name, a criticality and a path or content selector.",
                )
            }
            guard names.insert(name).inserted
            else { throw RuleFailure("Repeated rule name \(name).") }
        }
        guard let level else { return nil }
        return .init(
            source: PullRuleMatch(
                path: config,
                line: header ?? levelLine,
                name: name ?? "Directory default",
                reason: reason,
                level: level,
            ),
            path: path,
            content: content,
        )
    }
}

private struct Scanner {
    var input: [UInt8]
    var index = 0
    var peek: UInt8? {
        index < input.count ? input[index] : nil
    }

    var finished: Bool {
        peek == nil || peek == 35
    }

    mutating func eat(_ token: String) -> Bool {
        guard input[index...].starts(with: token.utf8) else { return false }
        index += token.utf8.count
        return true
    }

    mutating func space() {
        while peek == 32 || peek == 9 {
            index += 1
        }
    }

    mutating func finish() throws {
        space()
        guard finished else { throw RuleFailure("Unexpected trailing value.") }
    }

    mutating func key() throws -> String {
        let start = index
        while let byte = peek, (97 ... 122).contains(byte) {
            index += 1
        }
        guard index > start else { throw RuleFailure("Expected a field name.") }
        let result = String(decoding: input[start ..< index], as: UTF8.self)
        space()
        guard eat("=") else { throw RuleFailure("Expected = after \(result).") }
        space()
        return result
    }

    mutating func string() throws -> String {
        guard let quote = peek, quote == 39 || quote == 34 else {
            throw RuleFailure("Expected a single-line quoted string.")
        }
        index += 1
        var bytes = [UInt8]()
        while let value = peek {
            index += 1
            if value == quote {
                return String(decoding: bytes, as: UTF8.self)
            }
            if value == 92, quote == 34 {
                guard let escaped = peek else { throw RuleFailure("Incomplete string escape.") }
                index += 1
                switch escaped {
                    case 34, 92: bytes.append(escaped)
                    case 98: bytes.append(8)
                    case 116: bytes.append(9)
                    case 110: bytes.append(10)
                    case 102: bytes.append(12)
                    case 114: bytes.append(13)
                    case 117, 85:
                        let length = escaped == 117 ? 4 : 8
                        guard index + length <= input.count
                        else { throw RuleFailure("Incomplete Unicode escape.") }
                        let digits = String(
                            decoding: input[index ..< index + length],
                            as: UTF8.self,
                        )
                        guard digits.utf8
                            .allSatisfy({
                                (48 ... 57).contains($0) || (65 ... 70).contains($0) || (97 ... 102)
                                    .contains($0) }),
                            let number = UInt32(digits, radix: 16),
                            let scalar = Unicode.Scalar(number)
                        else { throw RuleFailure("Invalid Unicode escape.") }
                        bytes += String(scalar).utf8
                        index += length
                    default: throw RuleFailure(
                            "Unsupported string escape. Use single quotes for regular expressions.",
                        )
                }
            } else {
                bytes.append(value)
            }
        }
        throw RuleFailure("Unterminated string.")
    }
}
