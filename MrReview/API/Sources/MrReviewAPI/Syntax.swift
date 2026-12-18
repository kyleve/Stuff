import Foundation

/// Optional presentation requests. A service without this operation can
/// still provide the same unmodified, independently cached source lines.
public enum SyntaxRequest: Codable, Sendable {
    case patch(PullRead, context: Int)
    case progress(ProgressTarget, part: Int)
    case snippet(language: String, source: String)
}

public enum SyntaxKind: String, Codable, CaseIterable, Sendable {
    case keyword
    case type
    case function
    case literal
    case string
    case comment
    case attribute
}

/// A one-based source line and a zero-based UTF-8 byte slice within that line.
/// A run never includes the terminator or supplies replacement text.
public struct SyntaxRun: Codable, Hashable, Sendable {
    public let line: Int
    public let start: Int
    public let length: Int
    public let kind: SyntaxKind

    public init(line: Int, start: Int, length: Int, kind: SyntaxKind) {
        self.line = line
        self.start = start
        self.length = length
        self.kind = kind
    }
}

public struct SyntaxPatch: Codable, Sendable, Equatable {
    public let old: [SyntaxRun]
    public let new: [SyntaxRun]

    public init(old: [SyntaxRun], new: [SyntaxRun]) {
        self.old = old
        self.new = new
    }

    /// Context has different coordinates, and sometimes different syntax,
    /// on the two sides of a change. Never ship spans for undisplayed lines.
    public func displayed(in lines: [PullLine]) -> Self {
        let before = Set(lines.compactMap(\.old))
        let after = Set(lines.compactMap(\.new))
        return Self(
            old: old.filter { before.contains($0.line) },
            new: new.filter { after.contains($0.line) },
        )
    }
}

/// Keep filenames and fence hints as data. Only these grammar identifiers
/// can cross the boundary into the renderer installed on the mini.
public enum SyntaxLanguage {
    public static func file(_ path: String) -> String? {
        let name = (path as NSString).lastPathComponent.lowercased()
        switch name {
            case "dockerfile": return "docker"
            case _ where name.hasSuffix(".md.source"): return "markdown"
            case "package.resolved", "package-lock.json", "contents.json", "composer.lock": return "json"
            case "rakefile", "gemfile", "fastfile", "podfile": return "ruby"
            default: return grammar((name as NSString).pathExtension)
        }
    }

    public static func grammar(_ hint: String) -> String? {
        guard hint.utf8.count <= 128, let word = hint.split(whereSeparator: \.isWhitespace).first
        else { return nil }
        let token = word.lowercased()
        switch token {
            case "swift", "python", "ruby", "shellscript", "javascript", "typescript",
                 "jsx", "tsx", "html", "css", "xml", "json", "jsonc", "toml", "yaml", "sql",
                 "go", "rust", "c", "cpp", "objective-c", "java", "kotlin", "diff", "markdown",
                 "docker", "graphql", "lua", "scss", "php", "csharp": return token
            case "py", "pyi", "python3": return "python"
            case "rb", "gemspec": return "ruby"
            case "sh", "shell", "bash", "zsh": return "shellscript"
            case "js", "mjs", "cjs": return "javascript"
            case "ts", "mts", "cts": return "typescript"
            case "yml": return "yaml"
            case "svg", "plist", "xib", "storyboard": return "xml"
            case "json5": return "jsonc"
            case "md", "mkd", "mdown": return "markdown"
            case "patch": return "diff"
            case "rs": return "rust"
            case "h": return "c"
            case "cc", "hpp", "cxx", "c++": return "cpp"
            case "m", "objc": return "objective-c"
            case "cs", "c#": return "csharp"
            case "kt", "kts": return "kotlin"
            case "dockerfile": return "docker"
            case "gql": return "graphql"
            default: return nil
        }
    }
}
