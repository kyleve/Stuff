import Foundation
import Markdown
import MrReviewAPI

public struct PullPlanReference: Hashable, Sendable {
    public let series: String
    public let phases: [String]
    public let revision: String
    public let proposal: Int
}

/// Parse only top-level sections. Examples in fences, quotes and HTML have no
/// authority to associate a PR with a writable plan.
public struct PullDescription {
    private let sections: [String: [any Markup]]
    public let changeCounts: PullChangeCounts?
    public let focusAreas: [String]
    public let focusCount: Int

    public init(_ body: String) {
        var result: [String: [any Markup]] = [:]
        var current: String?
        var changeCountHeadings = 0
        for node in Document(parsing: body).children {
            if let heading = node as? Heading, heading.level <= 2 {
                current = heading.level == 2 ? heading.plainText : nil
                if current == "Change counts" {
                    changeCountHeadings += 1
                }
            } else if let current, !(node is HTMLBlock) {
                result[current, default: []].append(node)
            }
        }
        sections = result
        let tables = result["Change counts"]?.compactMap { $0 as? Table } ?? []
        if changeCountHeadings == 1, tables.count == 1, let table = tables.first {
            changeCounts = PullChangeCounts(table: table, source: body)
        } else {
            changeCounts = nil
        }
        let preview = PullFocusPreview(Self.focusNodes(in: result["Review focus"] ?? []))
        focusAreas = preview.areas
        focusCount = preview.count
    }

    public var hasPlanSection: Bool {
        sections["Plan"] != nil
    }

    public var references: [PullPlanReference] {
        (sections["Plan"] ?? []).compactMap { node in
            guard let list = node as? UnorderedList else { return nil }
            var values = [String: String]()
            for item in list.children {
                guard item.childCount == 1, let text = (item.child(at: 0) as? Paragraph)?.plainText,
                      let colon = text.firstIndex(of: ":") else { return nil }
                let key = String(text[..<colon])
                guard values[key] == nil else { return nil }
                values[key] = String(text[text.index(after: colon)...])
                    .trimmingCharacters(in: .whitespaces)
            }
            guard values.count == 4, let path = values["Plan"], path.hasPrefix("Plans/"),
                  let phase = values["Phase"], let revision = values["Revision"],
                  UUID(uuidString: revision) != nil,
                  let number = values["Planning PR"], number.first == "#",
                  let proposal = Int(number.dropFirst()), proposal > 0 else { return nil }
            let series = String(path.dropFirst(6))
            let phases = phase.components(separatedBy: ",")
                .map { $0.trimmingCharacters(in: .whitespaces) }
            guard !series.isEmpty, !series.contains("/"), series != ".", series != "..",
                  phases.allSatisfy(Reference.isPhase)
            else { return nil }
            return PullPlanReference(
                series: series,
                phases: phases,
                revision: revision.lowercased(),
                proposal: proposal,
            )
        }
    }

    public var invalidPlanLists: Bool {
        guard let items = sections["Plan"] else { return false }
        return references.isEmpty || items.filter { $0 is UnorderedList }.count != references.count
    }

    private static func focusNodes(in section: [any Markup]) -> [any Markup] {
        section.flatMap { node -> [any Markup] in
            if node is UnorderedList || node is OrderedList {
                return Array(node.children)
            }
            return [node]
        }
    }

    public func focus(
        repository: String,
        diff: PullDiff,
        contents: (PullFile, PullSide) throws -> Data,
        patch: (PullFile) throws -> PullPatch,
    ) -> [PullFocus] {
        let nodes = Self.focusNodes(in: sections["Review focus"] ?? [])
        // One paragraph can mention thousands of paths. Bound both Git work and
        // repeated display text. The original description stays available.
        var remaining = 64
        var truncated = false
        var results = nodes.flatMap { node -> [PullFocus] in
            guard remaining > 0 else { truncated = true; return [] }
            let full = node.format().trimmingCharacters(in: .whitespacesAndNewlines)
            let reason = full.utf8.count > 2048 ? String(
                decoding: full.utf8.prefix(2048),
                as: UTF8.self,
            ) + "…" : full
            func unresolved(_ issue: String) -> PullFocus {
                PullFocus(reason: reason, fileID: nil, side: nil, lines: nil, issue: issue)
            }
            // Git distinguishes canonically equivalent spellings of the same path.
            var seen = Set<Data>()
            let unique = Self.targets(node).filter { seen.insert(Data($0.utf8)).inserted }
            let links = unique.prefix(remaining)
            truncated = truncated || unique.count > remaining
            remaining -= max(1, links.count)
            if links.isEmpty {
                return [unresolved("No exact file or line target.")]
            }
            return links.map { target in
                let matches = diff.files
                    .filter {
                        [$0.old, $0.new].compactMap(\.self)
                            .contains { $0.rawPath == Data(target.utf8) }
                    }
                if matches.count == 1, let file = matches.first {
                    return PullFocus(
                        reason: reason,
                        fileID: file.id,
                        side: nil,
                        lines: nil,
                        issue: nil,
                    )
                }
                guard let url = URLComponents(string: target), url.scheme == "https",
                      url.percentEncodedHost == "github.com",
                      url.user == nil, url.password == nil, url.port == nil,
                      url.query == nil || url.query == "plain=1"
                else { return unresolved("Check the original reference.") }
                let parts = url.percentEncodedPath.split(
                    separator: "/",
                    maxSplits: 5,
                    omittingEmptySubsequences: false,
                )
                guard parts.count == 6, parts[0].isEmpty,
                      parts[1 ... 2].joined(separator: "/").lowercased() == repository.lowercased(),
                      parts[3] == "blob", let path = String(parts[5]).removingPercentEncoding
                else {
                    return unresolved("The link does not identify a source in this repository.")
                }
                let side: PullSide
                if parts[4] == diff.head {
                    side = .new
                } else if parts[4] == diff.mergeBase {
                    side = .old
                } else {
                    return unresolved("The link points outside this comparison.")
                }
                let candidates = diff.files
                    .filter { (side == .old ? $0.old : $0.new)?.rawPath == Data(path.utf8) }
                guard candidates.count == 1,
                      let file = candidates.first
                else { return unresolved("The path is missing or ambiguous.") }
                if url.percentEncodedFragment == nil {
                    return PullFocus(
                        reason: reason,
                        fileID: file.id,
                        side: side,
                        lines: nil,
                        issue: nil,
                    )
                }
                guard let fragment = url.fragment, !fragment.isEmpty
                else { return unresolved("Check the original reference.") }
                do {
                    let bytes = try contents(file, side)
                    guard let text = String(data: bytes, encoding: .utf8),
                          !bytes.contains(0) else { return unresolved("Source text unavailable.") }
                    let range: ClosedRange<Int>
                    if let match = fragment.wholeMatch(of: /L([0-9]+)(?:-L([0-9]+))?/),
                       let lower = Int(match.1), let upper = Int(match.2 ?? match.1), lower > 0,
                       upper >= lower
                    {
                        let count = bytes
                            .reduce(0) { $0 + ($1 == 10 ? 1 : 0) } +
                            (bytes.last == 10 || bytes.isEmpty ? 0 : 1)
                        guard upper <= count
                        else { return unresolved("The line range is outside the file.") }
                        range = lower ... upper
                    } else {
                        guard path.lowercased().hasSuffix(".md"), let section = Self.section(
                            fragment,
                            in: text,
                        ) else {
                            return unresolved("The heading or range is missing or ambiguous.")
                        }
                        let changed = try patch(file).lines.contains { line in
                            let number = side == .old ? line.old : line.new
                            return (line.kind == .addition || line.kind == .deletion) && number
                                .map(section.contains) == true
                        }
                        guard changed
                        else {
                            return unresolved("This heading contains no verified changed lines.")
                        }
                        range = section
                    }
                    return PullFocus(
                        reason: reason,
                        fileID: file.id,
                        side: side,
                        lines: range,
                        issue: nil,
                    )
                } catch { return unresolved("Could not verify the referenced source.") }
            }
        }
        if truncated {
            results.append(PullFocus(
                reason: "More review focus references",
                fileID: nil,
                side: nil,
                lines: nil,
                issue: "Open the full description for the remaining references.",
            ))
        }
        return results
    }

    private static func targets(_ node: any Markup) -> [String] {
        if let link = node as? Link, let destination = link.destination {
            return [destination]
        }
        if let code = node as? InlineCode {
            return [code.code]
        }
        if let text = node as? Text {
            return text.string.split(whereSeparator: { $0.isWhitespace })
                .map { String($0).trimmingCharacters(in: CharacterSet(charactersIn: ",;:()")) }
                .filter { $0.contains("/") || $0.contains(".") && !$0.hasSuffix(".") }
        }
        return node.children.flatMap(targets)
    }

    private static func section(_ fragment: String, in text: String) -> ClosedRange<Int>? {
        let headings = Document(parsing: text).children.compactMap { $0 as? Heading }
        // GitHub adds numeric suffixes for repeated headings. A literal
        // suffixed heading can collide with an earlier generated anchor.
        let slugs = headings.map { Reference.slug($0.plainText) }
        if let dash = fragment.lastIndex(of: "-"),
           Int(fragment[fragment.index(after: dash)...]) != nil,
           slugs.filter({ $0 == String(fragment[..<dash]) }).count > 1
        {
            return nil
        }
        let matches = headings.indices.filter { Reference.slug(headings[$0].plainText) == fragment }
        guard matches.count == 1, let i = matches.first,
              let start = headings[i].range?.lowerBound.line else { return nil }
        let next = headings.dropFirst(i + 1).first { $0.level <= headings[i].level }
        let count: Int = text.utf8
            .reduce(0) { $0 + ($1 == 10 ? 1 : 0) } + (text.utf8.last == 10 ? 0 : 1)
        let end: Int = next.flatMap(\.range).map { $0.lowerBound.line - 1 } ?? count
        return start ... max(start, end)
    }
}

public struct RegisteredProposal: Sendable {
    public let inventoryPath: String
    public let checksum: String
    public let pageID: String
    public let parent: String?
}

extension PlanLibrary {
    /// Verify the page, assets and complete inventory under the same series lock.
    public func proposal(_ reference: PullPlanReference) throws -> RegisteredProposal {
        let transaction = try DiscussionTransaction(library: self, series: reference.series)
        defer { withExtendedLifetime(transaction) {} }
        let archive = try Archive(series: transaction.root, name: reference.series)
        let snapshot = try archive.read(reference.revision)
        var page = snapshot.content.pages.first { $0.path == "README.md" }
        for phase in reference.phases {
            let matches = snapshot.content.pages.filter { $0.path.hasPrefix(phase + "-") }
            guard matches.count == 1
            else { throw DocumentError.invalid("Unknown or ambiguous phase.") }
            if reference.phases.count == 1 {
                page = matches.first
            }
        }
        guard let page, let name = archive.names[reference.revision],
              let checksum = archive.checksums[reference.revision]
        else {
            throw DocumentError.invalid("Incomplete proposal.")
        }
        return RegisteredProposal(
            inventoryPath: "Plans/\(reference.series)/review/versions/\(name)/inventory.json",
            checksum: checksum,
            pageID: page.id,
            parent: archive.revisions[reference.revision]?.base,
        )
    }
}
