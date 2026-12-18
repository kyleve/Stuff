import Foundation
import MrReviewAPI
import MrReviewDocuments

private struct ArchivedPage {
    let revision: PullRevision
    let location: ArchiveLocation
    let owners: [String: String]

    init(
        location: ArchiveLocation,
        revision item: PullRevision,
        git: PullGit,
        commit: String,
    ) throws {
        self.location = location
        revision = item
        var folders = [item.id: location.directory]
        if item.inputs.values.contains(where: { $0.owner != item.id }) {
            let bytes = try git.git([
                "ls-tree",
                "-z",
                "--name-only",
                commit,
                "--",
                ":(literal)" + location.versions,
            ])
            for name in bytes.split(separator: 0) {
                guard let path = String(data: name, encoding: .utf8),
                      path.utf8.starts(with: location.versions.utf8) else { continue }
                let directory = String(path.dropFirst(location.versions.count))
                let id = String(directory.prefix(36))
                guard UUID(uuidString: id) != nil else { continue }
                guard folders[id] == nil || folders[id] == directory else { throw Access.invalid }
                folders[id] = directory
            }
        }
        owners = folders
    }

    func resolve(_ logical: String) -> (path: String, digest: String)? {
        guard let index = revision.inputs.index(forKey: logical),
              revision.inputs[index].key.utf8.elementsEqual(logical.utf8) else { return nil }
        let input = revision.inputs[index].value
        guard let name = owners[input.owner] else { return nil }
        return (location.versions + name + "/" + input.file, input.digest)
    }
}

/// A figure handle belongs to one parsed page. Even if a client guesses a
/// different path's ID, it cannot turn this route into a repository file read.
struct PullDocumentSnapshot {
    let git: PullGit
    let commit: String
    let page: PullPage
    private let archive: ArchivedPage?

    init(git: PullGit, diff: PullDiff, fileID: String, side: PullSide) throws {
        guard let file = diff.files.first(where: { $0.id == fileID }),
              let blob = side == .new ? file.new : file.old,
              ["100644", "100755"].contains(blob.mode), blob.rawPath == Data(blob.path.utf8)
        else { throw Access.missing }
        self.git = git
        let commit = side == .new ? diff.head : diff.mergeBase
        self.commit = commit
        let bytes: Data
        let path: String
        let lowercased = blob.path.lowercased()
        if lowercased.hasSuffix(".md.source") || lowercased.hasSuffix(".svg.source") {
            guard let location = ArchiveLocation(blob.path),
                  blob.path.hasPrefix(location.root + "files/")
            else { throw Access.unsupported }
            // Normally all three blobs are present in the same comparison.
            // Read them in one Git process, even when a long plan has many figures.
            let metadata = Set(["inventory.json", "README.md"]
                .map { Data((location.root + $0).utf8) })
            var listed = [Data: String]()
            for file in diff.files {
                guard let entry = side == .new ? file.new : file.old,
                      metadata.contains(entry.rawPath), entry.mode == "100644" else { continue }
                listed[entry.rawPath] = entry.oid
            }
            let objects = try git.archiveObjects([blob.oid] + listed.values)
            guard let source = objects[blob.oid], source.count <= PullGit.maxTextBytes
            else { throw Access.invalid }
            bytes = source
            let item = try location.revision { name in
                if let oid = listed[Data(name.utf8)], let data = objects[oid] {
                    return data
                }
                return try git.blob(commit: commit, path: name)
            }
            let archived = try ArchivedPage(
                location: location,
                revision: item,
                git: git,
                commit: commit,
            )
            let relative = blob.path.dropFirst((location.root + "files/").count)
                .dropLast(".source".count)
            path = "Plans/\(location.series)/" + relative
            guard let input = archived.resolve(path), Data(input.path.utf8) == blob.rawPath,
                  input.digest == digest(bytes) else { throw Access.invalid }
            archive = archived
        } else {
            bytes = try git.bytes(blob.oid, limit: PullGit.maxTextBytes)
            path = blob.path
            archive = nil
        }
        do {
            page = try PullPage(path: path, bytes: bytes)
        } catch is DocumentError {
            throw Access.unsupported
        }
    }

    func document(diff: PullDiff, side: PullSide) -> PullMarkdown {
        var files = [Data: PullFile]()
        var ambiguous = Set<Data>()
        for file in diff.files {
            guard let blob = side == .new ? file.new : file.old,
                  ["100644", "100755"].contains(blob.mode) else { continue }
            // Several copies can share one old path. Never pick a destination
            // merely because it happened to appear first in the manifest.
            if files.updateValue(file, forKey: blob.rawPath) != nil {
                ambiguous.insert(blob.rawPath)
            }
        }
        var inherited = [String: (oid: String, digest: String)]()
        let document = page.document { logical in
            let path: String
            if let archive {
                guard let input = archive.resolve(logical) else { return nil }
                path = input.path
            } else {
                path = logical
            }
            let raw = Data(path.utf8)
            guard !ambiguous.contains(raw), let file = files[raw] else { return nil }
            if let archive, let input = archive.revision.inputs[logical],
               input.owner != archive.revision.id, let blob = side == .new ? file.new : file.old
            {
                inherited[logical] = (blob.oid, input.digest)
            }
            return file.id
        }
        guard !inherited.isEmpty else { return document }

        // A sibling owned by a previous revision has its own inventory.
        // Follow it only if both revisions agree about the original bytes.
        let links: [String: String]
        do {
            let objects = try git.archiveObjects(Array(Set(inherited.values.map(\.oid))))
            let hashes = objects.mapValues(digest)
            links = document.links.filter { path, _ in
                guard let expected = inherited[path] else { return true }
                return hashes[expected.oid] == expected.digest
            }
        } catch {
            links = document.links.filter { inherited[$0.key] == nil }
        }
        return PullMarkdown(
            page: document.page,
            source: document.source,
            links: links,
            assets: document.assets,
        )
    }

    func asset(_ id: String) throws -> (Data, ReviewAsset) {
        try page.asset(id: id) { logical in
            let path: String
            let expected: String?
            if let archive {
                guard let input = archive.resolve(logical) else { throw Access.missing }
                path = input.path
                expected = input.digest
            } else {
                path = logical
                expected = nil
            }
            guard let bytes = try git.optionalBlob(
                commit: commit,
                path: path,
                limit: PullGit.maxImageBytes,
            ), expected == nil || expected == digest(bytes) else { throw Access.missing }
            return bytes
        }
    }
}

extension Library {
    func pullDocument(
        _ target: PullRead,
        side: PullSide,
        token: String,
    ) async throws -> PullMarkdown {
        let source = try pullSource(id: target.id, token: token)
        guard source.registration == target.registration else { throw Access.stale }
        return try await checkedPull(target.id, source, token) { files in
            let diff = try files.read(target.comparison, id: target.id).diff
            let snapshot = try PullDocumentSnapshot(
                git: files.git,
                diff: diff,
                fileID: target.fileID,
                side: side,
            )
            return snapshot.document(diff: diff, side: side)
        }
    }

    func pullDocumentAsset(
        _ target: PullRead,
        side: PullSide,
        assetID: String,
        token: String,
    ) async throws -> Asset {
        let source = try pullSource(id: target.id, token: token)
        guard source.registration == target.registration else { throw Access.stale }
        let (bytes, metadata) = try await checkedPull(target.id, source, token) { files in
            let diff = try files.read(target.comparison, id: target.id).diff
            let snapshot = try PullDocumentSnapshot(
                git: files.git,
                diff: diff,
                fileID: target.fileID,
                side: side,
            )
            do {
                return try snapshot.asset(assetID)
            } catch is DocumentError {
                throw Access.missing
            }
        }
        let result: Result<Asset, any Error>
        do {
            result = try await .success(preview(bytes, metadata: metadata))
        } catch { result = .failure(error) }
        guard try await verifyPullAccess(id: target.id, token: token) == source
        else { throw Access.stale }
        return try result.get()
    }
}
