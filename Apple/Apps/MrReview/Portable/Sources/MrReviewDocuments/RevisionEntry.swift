import Foundation
import MrReviewAPI

public typealias RevisionChange = ReviewInputChange

/// Serialize this privately before drafting the explanation. Reuse exactly the
/// same request after an interruption. The machine registration stays out of Git.
public struct PreparedRevision: Codable, Equatable, Sendable {
    public let id: String
    public let parents: [String]
    public let digest: String
    public let changes: [RevisionChange]
    let registration: String
    let guidance: [GuidanceReference]?
}

struct StoredInput: Codable, Equatable {
    let path: String
    let owner: String
    let digest: String

    var file: String {
        "files/" + path + ".source"
    }
}

/// Commit the explanation once as prose. The manifest authenticates its exact
/// bytes against accidental edits, while publication checks compare old trees.
struct RevisionEntry: Codable {
    let format: Int
    let series: String
    let id: String
    let title: String
    let author: String
    let created: Date
    let digest: String
    let parents: [String]
    let base: String?
    let order: [String]
    let inputs: [StoredInput]
    let logDigest: String
    let guidance: [GuidanceReference]?

    static let inventory = "inventory.json"
    static let log = "README.md"
    static let metadataLimit = 2 * 1024 * 1024

    static func validID(_ value: String) -> Bool {
        UUID(uuidString: value)?.uuidString.lowercased() == value
    }

    static func name(id: String, title: String) -> String {
        let slug = title.lowercased()
            .split(whereSeparator: { !$0.isASCII || !$0.isLetter && !$0.isNumber })
            .joined(separator: "-").prefix(48)
        return id + "-" + (slug.isEmpty ? "revision" : String(slug))
    }

    static func validateLabel(_ text: String) throws {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, text.utf8.count <= 512,
              !text.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains)
        else { throw DocumentError.invalid("Provide a nonempty, single-line title and author.") }
    }

    static func header(
        id: String,
        title: String,
        author: String,
        created: Date,
        parents: [String],
        base: String?,
        names: [String: String],
    ) throws -> String {
        try validateLabel(title)
        try validateLabel(author)
        let links = try parents.map { parent -> String in
            guard let name = names[parent]
            else { throw DocumentError.invalid("Missing parent \(parent).") }
            return "[\(parent)](../\(name)/README.md)" +
                (parents.count > 1 && parent == base ? " (comparison base)" : "")
        }.joined(separator: ", ")
        return """
        # \(title)

        - Revision \(id)
        - Recorded \(created.ISO8601Format()) by \(author)
        - Parents \(links.isEmpty ? "none" : links)
        - [Captured inputs and reading order](inventory.json)

        ## Why


        """
    }

    /// Keep the author's exact prose first, then link to the bytes it describes.
    /// For a deletion the only accessible copy is on a parent.
    static func sources(
        inputs: [StoredInput],
        parents: [RevisionEntry],
        names: [String: String],
        changes: [RevisionChange],
    ) throws -> String {
        let changed = Set(changes.map(\.path))
        guard !changed.isEmpty else { return "" }
        let safeURL = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "/-._~"))
        var lines = ["", "", "## Changed sources", ""]
        for path in changed.sorted() {
            let current = inputs.first { $0.path == path }
            guard let input = current ?? parents.lazy.flatMap(\.inputs)
                .first(where: { $0.path == path }),
                let name = names[input.owner],
                let target = input.file.addingPercentEncoding(withAllowedCharacters: safeURL)
            else {
                throw DocumentError.invalid("Missing source link for \(path).")
            }
            let label = path.replacingOccurrences(of: "[", with: "\\[").replacingOccurrences(
                of: "]",
                with: "\\]",
            )
            let removed = current == nil ? " (removed, last copy)" : ""
            lines.append("- [\(label)](../\(name)/\(target))\(removed)")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    func revision(
        log: Data,
        names: [String: String],
        entries: [RevisionEntry],
        changes: [RevisionChange],
    ) throws -> ReviewRevision {
        let header = try Self.header(
            id: id,
            title: title,
            author: author,
            created: created,
            parents: parents,
            base: base,
            names: names,
        )
        let footer = try Self.sources(
            inputs: inputs,
            parents: entries,
            names: names,
            changes: changes,
        )
        let body = log.dropFirst(header.utf8.count)
        guard Identity.digest(log) == logDigest, log.starts(with: header.utf8),
              body.suffix(footer.utf8.count).elementsEqual(footer.utf8),
              let explanation = String(data: body.dropLast(footer.utf8.count), encoding: .utf8)
        else { throw DocumentError.invalid("Missing or changed explanation in \(id).") }
        return ReviewRevision(
            id: id,
            title: title,
            author: author,
            explanation: explanation,
            digest: digest,
            created: created,
            parents: parents,
            base: base,
            order: order,
            changes: changes,
        )
    }

    static func changes(
        parents: [RevisionEntry],
        inputs: [StoredInput],
    ) throws -> [RevisionChange] {
        let current = Dictionary(uniqueKeysWithValues: inputs.map { ($0.path, $0.digest) })
        let bases: [RevisionEntry?] = parents.isEmpty ? [nil] : parents
        // A merge can repeat the same large set of paths against many tips.
        // Bound the expanded summary while deriving it from the inventories.
        var remaining = metadataLimit - 2
        var result: [RevisionChange] = []
        let encoder = JSONEncoder()
        for parent in bases {
            let old = Dictionary(uniqueKeysWithValues: (parent?.inputs ?? []).map { (
                $0.path,
                $0.digest,
            ) })
            for path in Set(old.keys).union(current.keys).sorted()
                where old[path] != current[path]
            {
                let change = RevisionChange(
                    path: path,
                    parent: parent?.id,
                    before: old[path],
                    after: current[path],
                )
                remaining -= try encoder.encode(change).count + 1
                guard remaining >= 0
                else { throw DocumentError.invalid("Expanded parent comparisons exceed 2 MiB.")
                }
                result.append(change)
            }
        }
        return result
    }

    static func requireReasons(_ explanation: String, changes: [RevisionChange]) throws {
        guard !explanation.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !explanation.utf8.contains(0)
        else {
            throw DocumentError.invalid("Explain this revision in Markdown.")
        }
        for path in Set(changes.map(\.path)).sorted() {
            let pattern = #"(?<![\p{L}\p{N}_/.-])"# + NSRegularExpression
                .escapedPattern(for: path) + #"(?![\p{L}\p{N}_/-]|\.[\p{L}\p{N}_])"#
            guard explanation.range(of: pattern, options: .regularExpression) != nil else {
                throw DocumentError.invalid("Mention the change to \(path) in the explanation.")
            }
        }
    }

    func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self) + Data([10])
    }

    static func decode(_ data: Data) throws -> Self {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let value = try decoder.decode(Self.self, from: data)
        guard value.format == (value.guidance == nil ? 1 : 2), try value.encoded() == data else {
            throw DocumentError.invalid("Unsupported or noncanonical revision inventory.")
        }
        return value
    }
}
