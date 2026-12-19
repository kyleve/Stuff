import Foundation

/// A source outline for the forms used by the repository's specifications.
/// Unknown expressions remain source. Declaration order implies no execution.
struct ProtocolOutline {
    struct Entry {
        let name: String
        let kind: String
        let start: Int
        let end: Int
        let detail: String
        let digest: String
        let reads: [String]
        let writes: [String]
    }

    private struct Mark {
        let name: String
        let kind: String
        let line: Int
        let singleLine: Bool
    }

    let entries: [Entry]
    let imports: [String]
    let plusCal: Bool
    let partial: Bool

    init(_ lines: [String]) {
        var lexer = ModelLexer()
        var marks = [Mark]()
        var imports = [String]()
        var variableNames = Set<String>()
        var clean = [String]()
        var variableDeclaration = false
        var plusCalVariables = PlusCalVariables()
        var definitions = false
        var limited = false
        var sectionEnds = Set<Int>()
        let builtins = Set([
            "Naturals",
            "Integers",
            "Reals",
            "Sequences",
            "FiniteSets",
            "Bags",
            "TLC",
            "Randomization",
            "Apalache",
        ])

        for (offset, line) in lines.enumerated() {
            let previousAlgorithm = lexer.inAlgorithm
            let code = lexer.code(line)
            var trimmed = code.trimmingCharacters(in: .whitespaces)
            // The first declaration can share the algorithm opener's source line.
            if !previousAlgorithm, lexer.inAlgorithm, let brace = trimmed.firstIndex(of: "{") {
                trimmed = String(trimmed[trimmed.index(after: brace)...]
                    .drop(while: \.isWhitespace))
            }
            clean.append(code)
            if previousAlgorithm != lexer.inAlgorithm || trimmed.hasPrefix("====") {
                definitions = false
                sectionEnds.insert(offset + 1)
            }
            if lexer.inAlgorithm && trimmed == "define {" {
                definitions = true; continue
            }
            if definitions && trimmed ==
                "}"
            {
                definitions = false; sectionEnds.insert(offset + 1); continue
            }
            if marks.count >= 512 {
                limited = true; continue
            }
            guard !trimmed.isEmpty else { continue }
            let ids = Self.tokens(in: trimmed)
            let lineNo = offset + 1
            func mark(_ name: String, _ kind: String, singleLine: Bool = false) {
                guard marks.count < 512 else { limited = true; return }
                marks.append(Mark(name: name, kind: kind, line: lineNo, singleLine: singleLine))
            }
            if lexer.inAlgorithm {
                var declaration = trimmed[...]
                if let first = ids.first, ["variables", "variable"].contains(first),
                   trimmed.hasPrefix(first)
                {
                    plusCalVariables.start()
                    declaration = declaration.dropFirst(first.count)
                }
                if plusCalVariables.active {
                    plusCalVariables.read(declaration) { name in
                        variableNames.insert(name)
                        mark(name, "Variable", singleLine: true)
                    }
                    continue
                }
            }
            guard let first = ids.first else { continue }
            // A bare declaration header has no source mark of its own. End the
            // preceding operator here, even when its first variable is on the next line.
            if !lexer.inAlgorithm,
               ["EXTENDS", "CONSTANT", "CONSTANTS", "VARIABLE", "VARIABLES"].contains(first)
            {
                sectionEnds.insert(lineNo)
            }
            if first == "EXTENDS" {
                for name in ids.dropFirst()
                    where !builtins.contains(name) && !imports.contains(name)
                {
                    imports.append(name)
                }
            } else if ids.contains("INSTANCE") {
                // A parameterized INSTANCE has its own substitutions. Display
                // the expression in source and don't attribute its effects here.
                limited = true
            }
            if !lexer.inAlgorithm, ["VARIABLE", "VARIABLES"].contains(first) {
                for name in ids.dropFirst() {
                    variableNames.insert(name)
                    mark(name, "Variable", singleLine: true)
                }
                variableDeclaration = ids.count == 1 || trimmed.hasSuffix(",")
                continue
            }
            if variableDeclaration {
                if !lexer.inAlgorithm, !trimmed.contains("="),
                   trimmed.first?.isLetter == true
                {
                    for name in ids {
                        variableNames.insert(name)
                        mark(name, "Variable", singleLine: true)
                    }
                    variableDeclaration = trimmed.hasSuffix(",")
                    continue
                }
                variableDeclaration = false
            }
            if definitions, let name = Self.definition(trimmed) {
                mark(name, "Operator")
            } else if lexer.inAlgorithm {
                if first == "process" || first == "fair" && ids.dropFirst().first == "process" {
                    let words = ids.drop(while: { $0 != "process" }).dropFirst()
                    if let name = words.first {
                        mark(name, first == "fair" ? "Fair process" : "Process", singleLine: false)
                    }
                } else if trimmed.hasPrefix(first + ":"), !trimmed.hasPrefix(first + ":=") {
                    mark(first, "Atomic step")
                } else if ["macro", "procedure"].contains(first) {
                    limited = true
                    sectionEnds.insert(lineNo)
                }
            } else if let name = Self.definition(trimmed), code.first?.isWhitespace != true {
                let kind = switch name {
                    case "Init": "Initial state"
                    case "Next": "Next-state relation"
                    case "Spec": "Specification"
                    default: "Operator"
                }
                mark(name, kind)
            } else if first == "ASSUME" {
                mark("Assumption", "Assumption")
            }
        }
        var entries = [Entry]()
        let endings = sectionEnds.sorted()
        for (i, mark) in marks.enumerated() {
            let next = i + 1 < marks.count ? marks[i + 1].line - 1 : lines.count
            var end = max(mark.line, next)
            if mark.singleLine {
                end = mark.line
            }
            if let boundary = endings
                .first(where: { $0 > mark.line && $0 <= end })
            {
                end = boundary - 1
            }
            while end > mark.line,
                  clean[end - 1].trimmingCharacters(in: .whitespaces).isEmpty
            {
                end -= 1
            }
            let original = lines[(mark.line - 1) ..< end].joined(separator: "\n")
            let code = clean[(mark.line - 1) ..< end].joined(separator: "\n")
            var kind = mark.kind
            if kind == "Operator", Self.primed.firstMatch(
                in: code,
                range: NSRange(code.startIndex..., in: code),
            ) != nil {
                kind = "Action"
            }
            let usage = mark.kind == "Variable" ? (reads: Set<String>(), writes: Set<String>()) :
                Self.usage(code, variables: variableNames)
            let prefix = original.prefix(2048)
            entries.append(.init(
                name: mark.name,
                kind: kind,
                start: mark.line,
                end: end,
                detail: String(prefix) +
                    (prefix.endIndex < original.endIndex ? "…" : ""),
                digest: Identity.digest(Data(original.utf8)),
                reads: usage.reads.sorted(),
                writes: usage.writes.sorted(),
            ))
        }
        self.entries = entries
        self.imports = imports
        plusCal = lexer.foundAlgorithm
        partial = limited || entries.isEmpty || lexer.unfinished || plusCalVariables.active ||
            plusCalVariables.partial
    }

    private static func definition(_ line: String) -> String? {
        guard let first = tokens(in: line).first, line.hasPrefix(first) else { return nil }
        let after = line.dropFirst(first.count).drop(while: \.isWhitespace)
        if after.hasPrefix("==") {
            return first
        }
        if after.first == "(", let end = after.firstIndex(of: ")"),
           after[after.index(after: end)...].drop(while: \.isWhitespace)
               .hasPrefix("==")
        {
            return first
        }
        return nil
    }

    private static let identifier = try! NSRegularExpression(pattern: #"[A-Za-z_][A-Za-z0-9_]*"#)
    private static let update = try! NSRegularExpression(pattern: #"'\s*=|:="#)
    private static let primed = try! NSRegularExpression(pattern: #"\b[A-Za-z_][A-Za-z0-9_]*'\s*="#)

    private static func tokens(in value: String) -> [String] {
        let string = value as NSString
        return identifier.matches(in: value, range: NSRange(location: 0, length: string.length))
            .map { string.substring(with: $0.range) }
    }

    private static func usage(
        _ value: String,
        variables: Set<String>,
    ) -> (reads: Set<String>, writes: Set<String>) {
        let string = value as NSString
        var reads = Set<String>()
        var writes = Set<String>()
        let range = NSRange(location: 0, length: string.length)
        let names = identifier.matches(in: value, range: range)
        let nameStarts = Dictionary(uniqueKeysWithValues: names.map { (
            NSMaxRange($0.range),
            $0.range.location,
        ) })
        let units = Array(value.utf16)
        func trimmed(_ offset: Int) -> Int {
            var end = offset
            while end > 0,
                  units[end - 1] == UInt8(ascii: " ") || (9 ... 13).contains(units[end - 1])
            {
                end -= 1
            }
            return end
        }
        var writeEnds = Set<Int>()
        var fieldEnds = Set<Int>()
        var previousUpdate = 0
        for token in update.matches(in: value, range: range) {
            var end = trimmed(token.range.location)
            // PlusCal updates the outer variable in taskPhase[self[2]] := value.
            // Work backwards over complete selectors; their index variables remain reads.
            if units[token.range.location] == UInt8(ascii: ":") {
                while end > previousUpdate {
                    if units[end - 1] == UInt8(ascii: "]") {
                        var depth = 1
                        end -= 1
                        while end > previousUpdate, depth > 0 {
                            end -= 1
                            if units[end] == UInt8(ascii: "]") {
                                depth += 1
                            }
                            if units[end] == UInt8(ascii: "[") {
                                depth -= 1
                            }
                        }
                        end = trimmed(end)
                    } else if let start = nameStarts[end] {
                        let dot = trimmed(start)
                        guard dot > previousUpdate,
                              units[dot - 1] == UInt8(ascii: ".") else { break }
                        fieldEnds.insert(end)
                        end = trimmed(dot - 1)
                    } else {
                        break
                    }
                }
            }
            if end > previousUpdate {
                writeEnds.insert(end)
            }
            previousUpdate = NSMaxRange(token.range)
        }
        for match in names {
            let name = string.substring(with: match.range)
            guard variables.contains(name),
                  !fieldEnds.contains(NSMaxRange(match.range)) else { continue }
            if writeEnds.contains(NSMaxRange(match.range)) {
                writes.insert(name)
            } else {
                reads.insert(name)
            }
        }
        return (reads, writes)
    }
}

/// An initializer can span lines. Only commas outside calls, sets, records and
/// tuples introduce a new variable. The lexer has already removed strings and comments.
private struct PlusCalVariables {
    private var closers = [Substring]()
    private var expectsName = true
    private(set) var active = false
    private(set) var partial = false

    mutating func start() {
        if active {
            partial = true
        }
        active = true
        expectsName = true
        closers.removeAll()
    }

    mutating func read(_ line: Substring, mark: (String) -> Void) {
        for match in line.matches(of: /[a-zA-Z_][a-zA-Z0-9_]*|<<|>>|\S/) {
            let token = match.output
            guard active else { partial = true; return }
            if expectsName {
                guard token.first?.isLetter == true || token.first == "_" else {
                    partial = true
                    active = false
                    return
                }
                mark(String(token))
                expectsName = false
                continue
            }
            switch token {
                case "(": closers.append(")")
                case "{": closers.append("}")
                case "[": closers.append("]")
                case "<<": closers.append(">>")
                case ")", "}", "]", ">>":
                    if closers.popLast() != token {
                        partial = true
                    }
                case "," where closers.isEmpty: expectsName = true
                case ";":
                    if !closers.isEmpty {
                        partial = true
                    }
                    active = false
                default: break
            }
        }
    }
}

/// Remove strings and nested comments while preserving the author's line
/// coordinates. PlusCal lives inside one special TLA+ comment. The generated
/// translation has a different coordinate space and never supplies authored nodes.
private struct ModelLexer {
    var foundAlgorithm = false
    var inAlgorithm = false
    var comments = 0
    var translated = false

    var unfinished: Bool {
        inAlgorithm || comments > 0 || translated
    }

    mutating func code(_ line: String) -> String {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if !inAlgorithm, comments == 0, trimmed.hasPrefix("\\* BEGIN TRANSLATION") {
            translated = true
        }
        if translated {
            if trimmed.hasPrefix("\\* END TRANSLATION") {
                translated = false
            }
            return ""
        }
        var remaining = line[...]
        var result = ""
        var string = false
        while !remaining.isEmpty {
            if string {
                if remaining.first == "\\" {
                    remaining = remaining.dropFirst(2)
                } else {
                    if remaining.first == "\"" {
                        string = false
                    }
                    remaining = remaining.dropFirst()
                }
            } else if remaining.hasPrefix("(*") {
                let body = remaining.dropFirst(2).drop(while: \.isWhitespace)
                if !inAlgorithm, comments == 0,
                   body.hasPrefix("--algorithm ") || body.hasPrefix("--fair algorithm ")
                {
                    foundAlgorithm = true
                    inAlgorithm = true
                    remaining = body
                } else {
                    comments += 1
                    remaining = remaining.dropFirst(2)
                }
                result += " "
            } else if remaining.hasPrefix("*)") {
                if comments > 0 {
                    comments -= 1
                } else if inAlgorithm {
                    inAlgorithm = false
                }
                remaining = remaining.dropFirst(2)
                result += " "
            } else if comments > 0 {
                remaining = remaining.dropFirst()
            } else if remaining.hasPrefix("\\*") {
                break
            } else if remaining.first == "\"" {
                result += " "
                string = true
                remaining = remaining.dropFirst()
            } else {
                result.append(remaining.first!)
                remaining = remaining.dropFirst()
            }
        }
        return result
    }
}
