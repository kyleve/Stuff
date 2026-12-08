import Foundation

struct RuleFailure: Error, CustomStringConvertible {
    let description: String
    init(_ message: String) {
        description = message
    }
}

/// One account covers parsing, expansion and every path and line in a file.
/// The deterministic ceiling also bounds work when the machine is fast.
final class RuleBudget {
    private let deadline = ContinuousClock.now.advanced(by: .seconds(1))
    private var remaining = 8_000_000
    private var untilClockCheck = 0
    private var states = 32768

    func spend(_ amount: Int = 1) throws {
        remaining -= amount
        untilClockCheck -= amount
        guard remaining >= 0 else { throw RuleFailure("Rule work limit exceeded.") }
        if untilClockCheck <= 0 {
            try checkTime()
            untilClockCheck = 256
        }
    }

    func reserveState() throws {
        states -= 1
        guard states >= 0
        else { throw RuleFailure("Too many compiled pattern states in this file.") }
    }

    func checkTime() throws {
        guard ContinuousClock.now < deadline
        else { throw RuleFailure("Rules exceeded one second.") }
    }
}

/// A Thompson automaton runs all alternatives together. At each scalar offset
/// each instruction can run once, even for nested loops with empty matches.
struct RulePattern {
    private enum Instruction {
        case accept
        case split(Int, Int)
        case start(Int)
        case end(Int)
        case consume(Characters, Int)
    }

    private let program: [Instruction]
    private let entry: Int

    init(_ source: String, budget: RuleBudget) throws {
        guard !source.isEmpty, source.utf8.count <= 1024 else {
            throw RuleFailure("A pattern needs 1 to 1024 UTF-8 bytes.")
        }
        var parser = Parser(input: Array(source.unicodeScalars))
        let tree = try parser.parse()
        var result = [Instruction.accept]
        func emit(_ instruction: Instruction) throws -> Int {
            guard result.count < 4096
            else { throw RuleFailure("Pattern expands beyond 4096 states.") }
            try budget.reserveState()
            result.append(instruction)
            return result.count - 1
        }
        // Compile backwards so a continuation is already known. The one
        // exception is a loop, whose exit and backward jump share a split.
        func compile(_ node: Node, then next: Int) throws -> Int {
            try budget.spend()
            switch node {
                case .start: return try emit(.start(next))
                case .end: return try emit(.end(next))
                case let .characters(set): return try emit(.consume(set, next))
                case let .sequence(parts):
                    var start = next
                    for part in parts.reversed() {
                        start = try compile(part, then: start)
                    }
                    return start
                case let .alternatives(parts):
                    var start = try compile(parts[0], then: next)
                    for part in parts.dropFirst() {
                        start = try emit(.split(
                            start,
                            compile(part, then: next),
                        ))
                    }
                    return start
                case let .repeated(part, minimum, maximum):
                    var start = next
                    if let maximum {
                        for _ in minimum ..< maximum {
                            start = try emit(.split(start, compile(part, then: start)))
                        }
                    } else {
                        let loop = try emit(.accept)
                        let body = try compile(part, then: loop)
                        result[loop] = .split(next, body)
                        start = loop
                    }
                    for _ in 0 ..< minimum {
                        start = try compile(part, then: start)
                    }
                    return start
            }
        }
        entry = try compile(tree, then: 0)
        program = result
    }

    func matches(_ text: String, budget: RuleBudget) throws -> Bool {
        var seen = Array(repeating: -1, count: program.count)
        var current = [Int]()
        var next = [Int]()
        var offset = 0
        var scalars = text.unicodeScalars.makeIterator()
        while true {
            let scalar = scalars.next()
            // Unanchored search can start here. Merge it with every match
            // already in flight, instead of rescanning the suffix.
            current.append(entry)
            while let state = current.popLast() {
                if seen[state] == offset {
                    continue
                }
                seen[state] = offset
                try budget.spend()
                switch program[state] {
                    case .accept: return true
                    case let .split(a, b): current.append(a); current.append(b)
                    case let .start(target): if offset == 0 {
                            current.append(target)
                        }
                    case let .end(target): if scalar == nil {
                            current.append(target)
                        }
                    case let .consume(set, target):
                        if let scalar,
                           try set.contains(scalar, budget: budget)
                        {
                            next.append(target)
                        }
                }
            }
            guard scalar != nil else { return false }
            swap(&current, &next)
            offset += 1
        }
    }
}

private struct Characters {
    var ranges: [ClosedRange<Unicode.Scalar>]
    var inverted = false

    func contains(_ value: Unicode.Scalar, budget: RuleBudget) throws -> Bool {
        try budget.spend(ranges.count)
        return ranges.contains { $0.contains(value) } != inverted
    }
}

private indirect enum Node {
    case start
    case end
    case characters(Characters)
    case sequence([Node])
    case alternatives([Node])
    case repeated(Node, Int, Int?)
}

private struct Parser {
    let input: [Unicode.Scalar]
    var position = 0
    var peek: Unicode.Scalar? {
        position < input.count ? input[position] : nil
    }

    func error(_ message: String) -> RuleFailure {
        RuleFailure("Pattern position \(position + 1). \(message)")
    }

    mutating func take() throws -> Unicode.Scalar {
        guard let value = peek else { throw error("Unexpected end.") }
        position += 1
        return value
    }

    mutating func eat(_ value: Unicode.Scalar) -> Bool {
        guard peek == value else { return false }
        position += 1
        return true
    }

    mutating func parse() throws -> Node {
        let node = try expression(depth: 0)
        guard peek == nil else { throw error("Unmatched closing parenthesis.") }
        return node
    }

    mutating func expression(depth: Int) throws -> Node {
        guard depth <= 32 else { throw error("Too many nested groups.") }
        var alternatives = [Node]()
        repeat {
            var parts = [Node]()
            while let symbol = peek, symbol != "|", symbol != ")" {
                try parts.append(term(depth: depth))
            }
            guard !parts.isEmpty else { throw error("Empty group or alternative.") }
            alternatives.append(.sequence(parts))
        } while eat("|")
        return .alternatives(alternatives)
    }

    mutating func term(depth: Int) throws -> Node {
        if eat("^") {
            return .start
        }
        if eat("$") {
            return .end
        }
        let atom: Node
        if eat("(") {
            atom = try expression(depth: depth + 1)
            guard eat(")") else { throw error("Missing closing parenthesis.") }
        } else if eat("[") {
            atom = try .characters(characterClass())
        } else if eat(".") {
            atom = .characters(Characters(ranges: ["\n" ... "\n"], inverted: true))
        } else {
            guard let value = peek, !"*+?{}]".unicodeScalars.contains(value) else {
                throw error("Unexpected operator or unsupported group.")
            }
            atom = try .characters(Characters(ranges: character()))
        }
        if eat("?") {
            return .repeated(atom, 0, 1)
        }
        if eat("+") {
            return .repeated(atom, 1, nil)
        }
        if eat("*") {
            return .repeated(atom, 0, nil)
        }
        if eat("{") {
            let minimum = try count()
            var maximum: Int? = minimum
            if eat(",") {
                maximum = peek == "}" ? nil : try count()
            }
            guard eat("}"),
                  maximum.map({ $0 >= minimum }) ?? true
            else { throw error("Invalid repetition range.") }
            return .repeated(atom, minimum, maximum)
        }
        return atom
    }

    mutating func count() throws -> Int {
        let start = position
        var value = 0
        while let scalar = peek, ("0" ... "9").contains(scalar) {
            value = value * 10 + Int(scalar.value - 48)
            guard value <= 1024 else { throw error("Repetition exceeds 1024.") }
            position += 1
        }
        guard position > start else { throw error("Expected a repetition count.") }
        return value
    }

    mutating func characterClass() throws -> Characters {
        let inverted = eat("^")
        var ranges = [ClosedRange<Unicode.Scalar>]()
        while !eat("]") {
            let first = try character()
            if peek == "-", position + 1 < input.count, input[position + 1] != "]" {
                position += 1
                let last = try character()
                guard first.count == 1, first[0].lowerBound == first[0].upperBound,
                      last.count == 1, last[0].lowerBound == last[0].upperBound,
                      first[0].lowerBound <= last[0].lowerBound
                else { throw error("Invalid character range.") }
                ranges.append(first[0].lowerBound ... last[0].lowerBound)
            } else {
                ranges += first
            }
        }
        guard !ranges.isEmpty else { throw error("Empty character class.") }
        return Characters(ranges: ranges, inverted: inverted)
    }

    mutating func character() throws -> [ClosedRange<Unicode.Scalar>] {
        var value = try take()
        if value == "\\" {
            value = try take()
            switch value {
                case "d": return ["0" ... "9"]
                case "s": return ["\t" ... "\r", " " ... " "]
                case "w": return ["A" ... "Z", "a" ... "z", "0" ... "9", "_" ... "_"]
                case "t": value = "\t"
                case "r": value = "\r"
                case "n": value = "\n"
                default:
                    guard #"\\.^$|?*+()[]{}-/"#.unicodeScalars.contains(value) else {
                        throw error("Unsupported escape.")
                    }
            }
        }
        return [value ... value]
    }
}
