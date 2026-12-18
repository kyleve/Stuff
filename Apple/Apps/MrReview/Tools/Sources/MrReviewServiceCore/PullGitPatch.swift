import Foundation
import MrReviewAPI
import MrReviewDocuments

extension PullFile {
    var textPatchIssue: String? {
        if isImage {
            return "Open the image comparison for this file."
        }
        if old?.mode == "160000" || new?.mode == "160000" {
            return "Submodule reference changed. Inspect the old and new commit IDs."
        }
        if additions == nil || deletions == nil {
            return "Binary content. Inspect the original file in Git."
        }
        return nil
    }
}

extension PullGit {
    /// Clients pass a handle. Only the service supplies the checked manifest.
    func patch(diff: PullDiff, fileID: String, context: Int = 3) throws -> PullPatch {
        guard (0 ... 100_000).contains(context),
              let file = diff.files.first(where: { $0.id == fileID }) else { throw Access.invalid }
        func unavailable(_ reason: String) -> PullPatch {
            PullPatch(file: file, lines: [], issue: reason)
        }
        if let issue = file.textPatchIssue {
            return unavailable(issue)
        }
        do {
            let old = try file.old.map { try textBlob($0.oid) }
            let new = try file.new.map { try textBlob($0.oid) }
            let lines: [PullLine]
            switch (old, new) {
                case (.some, .some):
                    if file.old?.oid == file.new?.oid {
                        lines = []
                    } else {
                        guard let first = file.old,
                              let last = file.new else { throw Access.invalid }
                        let patch = try git([
                            "diff",
                            "--no-ext-diff",
                            "--no-textconv",
                            "--no-color",
                            "--text",
                            "--unified=\(context)",
                            first.oid,
                            last.oid,
                        ])
                        lines = try UnifiedPatch.decode(patch)
                    }
                case let (nil, .some(bytes)):
                    lines = try UnifiedPatch.whole(bytes, side: .new)
                case let (.some(bytes), nil):
                    lines = try UnifiedPatch.whole(bytes, side: .old)
                case (nil, nil): throw Access.invalid
            }
            guard lines.count(where: { $0.kind == .addition }) == file.additions,
                  lines.count(where: { $0.kind == .deletion }) == file.deletions
            else {
                return unavailable(
                    "The displayed lines do not cover the Git change. Inspect it in Git.",
                )
            }
            return PullPatch(
                file: file,
                lines: lines,
                issue: nil,
                oldCodeLines: codeLines(file.old, bytes: old, lines: lines, side: .old),
                newCodeLines: codeLines(file.new, bytes: new, lines: lines, side: .new),
            )
        } catch let problem as HostProblem {
            return unavailable(problem.message)
        }
    }

    /// The visible patch can start inside a fence. Consult only the bytes
    /// already read for this side, without resolving links or loading assets.
    private func codeLines(
        _ blob: PullBlob?,
        bytes: Data?,
        lines: [PullLine],
        side: PullSide,
    ) -> IndexSet? {
        guard let blob, let bytes, !lines.isEmpty, bytes.count <= SyntaxCache.fileLimit,
              blob.mode == "100644" || blob.mode == "100755"
        else { return nil }
        let path = blob.path
            .hasSuffix(".md.source") ? String(blob.path.dropLast(".source".count)) : blob.path
        guard SyntaxLanguage.file(path) == "markdown",
              bytes.range(of: Data("```".utf8)) != nil || bytes.range(of: Data("~~~".utf8)) != nil
        else { return nil }
        let visible = IndexSet(lines.compactMap { side == .old ? $0.old : $0.new })
        guard let last = visible.last, visible.count != last,
              let page = try? PullPage(path: path, bytes: bytes) else { return nil }
        var code = IndexSet()
        for block in page.document(fileID: { _ in nil }).page.blocks
            where block.kind == .code || block.kind == .diagram
        {
            code.insert(integersIn: block.line ... block.endLine)
        }
        code.formIntersection(visible)
        return code.isEmpty ? nil : code
    }

    private func textBlob(_ oid: String) throws -> Data {
        let data = try bytes(oid, limit: Self.maxTextBytes)
        guard !data.contains(0), String(data: data, encoding: .utf8) != nil else {
            throw HostProblem(
                "This file is binary or has unsupported text encoding. Inspect it in Git.",
            )
        }
        return data
    }
}

enum UnifiedPatch {
    // Limit the decoded response as well as input bytes. A tiny file with a
    // newline per byte can otherwise turn into millions of separate JSON rows.
    private static let maxRows = 25000
    private static let tooLarge =
        HostProblem("This patch has too many lines for one view. Inspect the full change in Git.")

    static func whole(_ bytes: Data, side: PullSide) throws -> [PullLine] {
        if bytes.isEmpty {
            return []
        }
        var lines = bytes.split(separator: 10, maxSplits: maxRows, omittingEmptySubsequences: false)
        if bytes.last == 10 {
            lines.removeLast()
        }
        guard lines.count < maxRows else { throw tooLarge }
        let added = side == .new
        let range = lines.count == 1 ? "1" : "1,\(lines.count)"
        var result = [PullLine(
            kind: .header,
            old: nil,
            new: nil,
            text: added
                ? "@@ -0,0 +\(range) @@" : "@@ -\(range) +0,0 @@",
        )]
        for (index, line) in lines.enumerated() {
            result.append(PullLine(
                kind: added ? .addition : .deletion,
                old: added ? nil : index + 1,
                new: added ? index + 1 : nil,
                text: String(decoding: line, as: UTF8.self),
            ))
        }
        if bytes.last != 10 {
            result.append(PullLine(
                kind: .note,
                old: nil,
                new: nil,
                text: "No newline at end of file",
            ))
        }
        return result
    }

    static func decode(_ patch: Data) throws -> [PullLine] {
        var old = 0
        var new = 0
        var result = [PullLine]()
        let rows = patch.split(separator: 10, maxSplits: maxRows + 8)
        for row in rows {
            guard result.count < maxRows else { throw tooLarge }
            if row.starts(with: "@@ ".utf8) {
                let header = String(decoding: row, as: UTF8.self)
                let parts = header.split(separator: " ", maxSplits: 3)
                guard parts.count == 4, parts[1].first == "-", parts[2].first == "+",
                      let from = Int(parts[1].dropFirst().prefix(while: { $0 != "," })),
                      let to = Int(parts[2].dropFirst().prefix(while: { $0 != "," }))
                else {
                    throw Access.invalid
                }
                old = from
                new = to
                result.append(PullLine(kind: .header, old: nil, new: nil, text: header))
                continue
            }
            // Ignore the blob names and patch metadata before the first hunk.
            guard !result.isEmpty else { continue }
            let text = String(decoding: row.dropFirst(), as: UTF8.self)
            switch row.first {
                case 32:
                    result.append(PullLine(kind: .context, old: old, new: new, text: text))
                    old += 1
                    new += 1
                case 43:
                    result.append(PullLine(kind: .addition, old: nil, new: new, text: text))
                    new += 1
                case 45:
                    result.append(PullLine(kind: .deletion, old: old, new: nil, text: text))
                    old += 1
                case 92:
                    result.append(PullLine(
                        kind: .note,
                        old: nil,
                        new: nil,
                        text: String(text.dropFirst()),
                    ))
                default: throw Access.invalid
            }
        }
        return result
    }
}
