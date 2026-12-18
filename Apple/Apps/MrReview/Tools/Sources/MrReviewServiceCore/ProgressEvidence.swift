import Darwin
import Foundation
import MrReviewAPI
import MrReviewDocuments
import Synchronization

struct ProgressBlob: Codable, Equatable {
    /// A code side, the Markdown page, or a particular figure in that page.
    let key: String
    let title: String
    let hash: String
    let mediaType: String?

    var isImage: Bool {
        mediaType != nil
    }

    /// Old decisions retain the exact side path only in this label. Use it
    /// solely to pick a grammar. The verified hash still selects all bytes.
    var syntaxLanguage: String? {
        guard !isImage else { return nil }
        if key == "page" {
            return SyntaxLanguage.file(title)
        }
        guard let side = PullSide(rawValue: key) else { return nil }
        let prefix = Self.prefix(side)
        guard title.hasPrefix(prefix),
              let suffix = [" · 100644", " · 100755"].first(where: { title.hasSuffix($0) })
        else { return nil }
        return SyntaxLanguage.file(String(title.dropFirst(prefix.count).dropLast(suffix.count)))
    }

    static func prefix(_ side: PullSide) -> String {
        side == .old ? "Base side · " : "Head · "
    }
}

/// The checkpoint references only verified, immutable bytes. A failure before
/// saving leaves at worst an unreferenced blob. Never evict to make a mark fit.
struct ProgressStorage: Sendable {
    let directory: URL
    let checks: ProgressChecks

    func url(_ hash: String) throws -> URL {
        guard PullGit.isHex(hash, length: 64) else { throw Access.invalid }
        return directory.appending(path: hash)
    }

    func verified(_ hash: String) -> Bool {
        do {
            let stamp = try ProgressChecks.Stamp(url(hash))
            if checks.known(hash, stamp) {
                return true
            }
            _ = try read(hash)
            checks.record(hash, stamp)
            return true
        } catch { return false }
    }

    func read(_ hash: String) throws -> Data {
        _ = try ProgressChecks.Stamp(url(hash))
        let bytes = try Data(contentsOf: url(hash))
        guard digest(bytes) == hash else { throw Access.unavailable }
        return bytes
    }

    func keep(
        _ bytes: Data,
        key: String,
        title: String,
        type: String? = nil,
    ) throws -> ProgressBlob {
        try Installation.secureDirectory(directory)
        let hash = digest(bytes)
        if !verified(hash) {
            try bytes.write(to: url(hash), options: .atomic)
            guard verified(hash) else { throw Access.unavailable }
        }
        return ProgressBlob(key: key, title: title, hash: hash, mediaType: type)
    }

    func failures(_ review: FileReview) -> Set<String> {
        let decisions = review.entries.values.map(\.decision) + [review.undo?.previous]
            .compactMap(\.self)
        let hashes = Set(decisions.flatMap { $0.mark?.evidence.map(\.hash) ?? [] })
            .union(review.entries.values.filter(\.withdrawn)
                .flatMap { $0.item.page?.map(\.hash) ?? [] })
        return Set(hashes.filter { !verified($0) })
    }

    func plan(_ snapshot: SeriesSnapshot, review: ProgressReview) throws -> ProgressInventory {
        let assets = Dictionary(uniqueKeysWithValues: snapshot.content.assets.map { ($0.id, $0) })
        var figures = [String: ProgressBlob]()
        var pages = try snapshot.content.pages.map { page -> ProgressItem in
            guard let source = snapshot.inputs[page.path] else { throw Access.unavailable }
            var blobs = try [keep(source, key: "page", title: page.path)]
            var issue = snapshot.content.issues.first { $0.hasPrefix(page.path + ":") }
            var included = Set<String>()
            for block in page.blocks where block.kind == .figure || block.kind == .diagram {
                guard let id = block.assetID, let asset = assets[id],
                      let bytes = snapshot.assets[id],
                      digest(bytes) == asset.digest
                else {
                    issue = "A referenced figure is unavailable. Restore it before marking this page."
                    continue
                }
                guard included.insert(id).inserted else { continue }
                if figures[id] == nil {
                    figures[id] = try keep(bytes, key: id, title: asset.path, type: asset.mediaType)
                }
                if let blob = figures[id] {
                    blobs.append(blob)
                }
            }
            let fingerprint =
                try digest(reviewJSON([digest(Data(page.path.utf8))] + blobs.flatMap { [
                    $0.key,
                    $0.hash,
                ] } + [issue ?? ""]))
            return ProgressItem(
                key: digest(Data(page.path.utf8)),
                id: page.id,
                path: page.path,
                fingerprint: fingerprint,
                label: "Plan " + String(snapshot.content.digest.prefix(12)),
                issue: issue,
                page: blobs,
            )
        }
        // A still-linked page that could not be read is not a withdrawal.
        // Count the gap and withhold acknowledgement until it can be inspected.
        for issue in snapshot.content.issues where issue.hasPrefix("Unavailable page: ") {
            let path = String(issue.dropFirst("Unavailable page: ".count))
            let key = digest(Data(path.utf8))
            if !pages.contains(where: { $0.key == key }) {
                pages.append(ProgressItem(
                    key: key,
                    id: "unavailable-" + key,
                    path: path,
                    fingerprint: "unavailable-" + key,
                    label: "Unavailable page",
                    issue: issue,
                    page: [],
                ))
            }
        }
        return ProgressInventory(
            review: review,
            files: pages,
            summary: nil,
            planDigest: snapshot.content.digest,
        )
    }

    /// Use the same bounded patch decoder as the ordinary reader. Hash into a
    /// disposable private object directory so Git never touches the checkout.
    func lines(before: ProgressBlob?, after: ProgressBlob?) throws -> [PullLine] {
        guard let before else {
            guard let after else { return [] }
            return try UnifiedPatch.whole(read(after.hash), side: .new)
        }
        guard let after else { return try UnifiedPatch.whole(read(before.hash), side: .old) }
        guard before.hash != after.hash else { return [] }
        _ = try read(before.hash)
        _ = try read(after.hash)
        let scratch = directory.appending(path: "diff-" + UUID().uuidString)
        try Installation.secureDirectory(scratch)
        defer { try? FileManager.default.removeItem(at: scratch) }
        _ = try PullGitProcess.local(
            scratch,
            ["init", "--bare", "--quiet", "--template=", "--initial-branch=unused", "."],
        )
        func hash(_ blob: ProgressBlob) throws -> String {
            let bytes = try PullGitProcess.local(
                scratch,
                ["hash-object", "-w", "--no-filters", "--", url(blob.hash).path],
            )
            let id = String(decoding: bytes, as: UTF8.self).trimmingCharacters(in: .newlines)
            guard PullGit.isHex(id, length: 40) else { throw Access.invalid }
            return id
        }
        let bytes = try PullGitProcess.local(
            scratch,
            [
                "diff",
                "--no-ext-diff",
                "--no-textconv",
                "--no-color",
                "--text",
                "--unified=3",
                hash(before),
                hash(after),
            ],
        )
        return try UnifiedPatch.decode(bytes)
    }
}

extension PinnedPull {
    func progress(review: ProgressReview) throws -> ProgressInventory {
        /// An established rename stays with the original side. A copy starts
        /// a separate file at its new path. Ambiguous collisions get distinct
        /// handles and no credit from an earlier file.
        func anchor(_ file: PullFile) throws -> Data {
            guard let path = (file.status == "C" ? file.new : file.old ?? file.new)?.rawPath
            else { throw Access.invalid }
            return path
        }
        let groups = try Dictionary(grouping: diff.files, by: anchor)
        let files = try diff.files.map { file -> ProgressItem in
            let path = try anchor(file)
            let ambiguous = groups[path]?.count != 1
            // The two exact Git blobs determine the patch including context,
            // deletions and binary data. The comparison-specific handle and
            // commit names must not prevent an identical rebase carrying over.
            let identity = PullFile(
                id: "",
                status: file.status,
                old: file.old,
                new: file.new,
                additions: file.additions,
                deletions: file.deletions,
            )
            let issue = !file.isImage && (file.additions == nil || file.deletions == nil) ?
                "The reader cannot verify this binary or submodule. Keep it outstanding." : nil
            let label = "Base side \(diff.mergeBase.prefix(12)) · head \(diff.head.prefix(12))"
            return try ProgressItem(
                key: ambiguous ? "uncertain-" + file.id : digest(path),
                id: file.id,
                path: file.path,
                fingerprint: digest(reviewJSON(identity)),
                label: label,
                issue: ambiguous ? "Ambiguous file identity. Inspect the complete change." : issue,
                page: nil,
            )
        }
        return ProgressInventory(
            review: review,
            files: files,
            summary: metadata.summary,
            planDigest: nil,
        )
    }
}

extension PullFiles {
    func progressEvidence(
        _ destination: PullDestination,
        item: ProgressItem,
        storage: ProgressStorage,
    ) throws -> [ProgressBlob] {
        let pin = try read(destination.comparison, id: destination.id)
        guard let file = pin.diff.files.first(where: { $0.id == item.id })
        else { throw Access.stale }
        if !file.isImage {
            let patch = try git.patch(diff: pin.diff, fileID: file.id)
            guard patch.issue == nil else { throw Access.unavailable }
        }
        var evidence = [ProgressBlob]()
        for side in [PullSide.old, .new] {
            guard let blob = file[side] else { continue }
            let title = ProgressBlob.prefix(side) + blob.path + " · " + blob.mode
            let bytes: Data
            if blob.imageType != nil {
                bytes = try git.image(diff: pin.diff, fileID: file.id, side: side)
            } else {
                bytes = try git.bytes(blob.oid, limit: PullGit.maxTextBytes)
                guard !bytes.contains(0),
                      String(data: bytes, encoding: .utf8) != nil else { throw Access.unavailable }
            }
            try evidence.append(storage.keep(
                bytes,
                key: side.rawValue,
                title: title,
                type: blob.imageType,
            ))
        }
        return evidence
    }
}

struct ProgressDifference: Sendable {
    struct Pair {
        let before: ProgressBlob?
        let after: ProgressBlob?
    }

    let before: String
    let after: String
    let pairs: [Pair]

    init(before: String, after: String, old: [ProgressBlob], new: [ProgressBlob]) {
        self.before = before
        self.after = after
        let keys = old.map(\.key) + new.map(\.key).filter { key in !old.contains { $0.key == key } }
        pairs = keys.compactMap { key in
            let left = old.first { $0.key == key }
            let right = new.first { $0.key == key }
            return left == right ? nil : Pair(before: left, after: right)
        }
    }

    func project(storage: ProgressStorage) -> ProgressComparison {
        let parts = pairs.map { pair -> ProgressPart in
            let left = pair.before
            let right = pair.after
            let title: String = if let left,
                                   let right
            {
                left.title == right.title ? left.title : left
                    .title + " → " + right.title
            } else if let left {
                "Removed · " + left.title
            } else {
                "Added · " + (right?.title ?? "")
            }
            let oldImage = left?.isImage == true
            let newImage = right?.isImage == true
            do {
                let lines = try storage.lines(
                    before: oldImage ? nil : left,
                    after: newImage ? nil : right,
                )
                return ProgressPart(
                    title: title,
                    lines: lines,
                    oldImage: oldImage,
                    newImage: newImage,
                )
            } catch {
                return ProgressPart(
                    title: title,
                    oldImage: oldImage,
                    newImage: newImage,
                    issue: "The saved source is unavailable. Inspect the full current file.",
                )
            }
        }
        return ProgressComparison(before: before, after: after, parts: parts)
    }
}

/// Avoid hashing a shared figure or a large unchanged baseline again on every
/// bookmark. Restart always verifies retained content from disk. A replacement,
/// edit, removal or permission change invalidates the process-local check.
final class ProgressChecks: Sendable {
    struct Stamp: Equatable {
        let inode: UInt64
        let size: Int64
        let seconds: Int
        let nanoseconds: Int

        init(_ url: URL) throws {
            var info = stat()
            guard lstat(url.path, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
                  info.st_uid == getuid(),
                  info.st_size <= 16 * 1024 * 1024 else { throw Access.unavailable }
            inode = info.st_ino
            size = info.st_size
            seconds = info.st_ctimespec.tv_sec
            nanoseconds = info.st_ctimespec.tv_nsec
        }
    }

    private let stamps = Mutex<[String: Stamp]>([:])

    func known(_ hash: String, _ stamp: Stamp) -> Bool {
        stamps.withLock { $0[hash] == stamp }
    }

    func record(_ hash: String, _ stamp: Stamp) {
        stamps.withLock { $0[hash] = stamp }
    }
}
