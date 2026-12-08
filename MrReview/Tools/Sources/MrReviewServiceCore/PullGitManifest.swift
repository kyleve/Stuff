import Foundation
import MrReviewAPI

extension PullGit {
    func manifest(id: String, base: String, mergeBase: String, head: String) throws -> PullDiff {
        // One invocation guarantees identical rename decisions and ordering
        // across metadata and counts. No NUL is legal inside a Git filename.
        let output = try git([
            "diff-tree",
            "-r",
            "--no-commit-id",
            "--raw",
            "--numstat",
            "-z",
            "--no-abbrev",
            "--no-ext-diff",
            "--no-textconv",
            "-M",
            "-C",
            "--find-copies-harder",
            "-l1000",
            mergeBase,
            head,
            "--",
        ])
        let files = try PullManifest.decode(output, comparison: id)
        return PullDiff(id: id, base: base, mergeBase: mergeBase, head: head, files: files)
    }
}

private struct Change {
    let status: String
    let old: PullBlob?
    let new: PullBlob?

    init(metadata: Data, path: Data, remaining: inout ArraySlice<Data>) throws {
        let fields = String(decoding: metadata.dropFirst(), as: UTF8.self).split(separator: " ")
        guard fields.count == 5, let letter = fields[4].first, "ACDMRT".contains(letter),
              !path.isEmpty else { throw Access.invalid }
        let destination: Data
        if letter == "C" || letter == "R" {
            guard let other = remaining.popFirst(), !other.isEmpty else { throw Access.invalid }
            destination = other
        } else {
            destination = path
        }
        func blob(_ name: Data, mode: Substring, oid: Substring) throws -> PullBlob {
            guard ["100644", "100755", "120000", "160000"].contains(mode),
                  PullGit.isHex(String(oid), length: 40) else { throw Access.invalid }
            let display = String(data: name, encoding: .utf8) ?? "<non-UTF8 path \(hex(name))>"
            return PullBlob(
                path: display,
                mode: String(mode),
                oid: String(oid),
                rawPath: Data(name),
            )
        }
        status = String(letter)
        old = letter == "A" ? nil : try blob(path, mode: fields[0], oid: fields[2])
        new = letter == "D" ? nil : try blob(destination, mode: fields[1], oid: fields[3])
    }

    func file(comparison: String, remaining: inout ArraySlice<Data>) throws -> PullFile {
        guard let record = remaining.popFirst() else { throw Access.invalid }
        let fields = record.split(separator: 9, maxSplits: 2, omittingEmptySubsequences: false)
        guard fields.count == 3 else { throw Access.invalid }
        if status == "C" || status == "R" {
            guard fields[2].isEmpty, remaining.popFirst() == old?.rawPath,
                  remaining.popFirst() == new?.rawPath else { throw Access.invalid }
        } else {
            guard fields[2] == (new ?? old)?.rawPath else { throw Access.invalid }
        }
        func count(_ bytes: Data) throws -> Int? {
            if bytes == Data("-".utf8) {
                return nil
            }
            guard let value = Int(String(decoding: bytes, as: UTF8.self)), value >= 0 else {
                throw Access.invalid
            }
            return value
        }
        // A snapshot stored as a three-line LFS pointer is still one image
        // stop. Never count pointer lines as text reviewed by the owner.
        let nonText = [old, new].compactMap(\.self)
            .contains { $0.imageType != nil || $0.mode == "160000" }
        let additions = try count(fields[0])
        let deletions = try count(fields[1])
        let id =
            digest(Data(comparison.utf8) + Data([0]) + (old?.rawPath ?? Data()) + Data([0]) +
                (new?.rawPath ?? Data()))
        return PullFile(
            id: id,
            status: status,
            old: old,
            new: new,
            additions: nonText ? nil : additions,
            deletions: nonText ? nil : deletions,
        )
    }
}

enum PullManifest {
    static func decode(_ data: Data, comparison: String) throws -> [PullFile] {
        if data.isEmpty {
            return []
        }
        guard data.last == 0 else { throw Access.invalid }
        var remaining = data.dropLast().split(separator: 0, omittingEmptySubsequences: false)[...]
        var changes = [Change]()
        while remaining.first?.first == 58 {
            guard let metadata = remaining.popFirst(), let path = remaining.popFirst() else {
                throw Access.invalid
            }
            try changes.append(Change(metadata: metadata, path: path, remaining: &remaining))
        }
        let files = try changes.map { try $0.file(comparison: comparison, remaining: &remaining) }
        guard remaining.isEmpty, Set(files.map(\.id)).count == files.count else {
            throw HostProblem("Git returned an incomplete file inventory. Refresh the comparison.")
        }
        return files
    }
}
