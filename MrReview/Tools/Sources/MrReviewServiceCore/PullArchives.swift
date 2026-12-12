import Foundation
import MrReviewAPI
import MrReviewDocuments

struct ArchiveIndexKey: Hashable {
    let registration: UUID
    let diff: String
}

extension Library {
    /// The Git trees, unlike the PR body and plan associations, do not change
    /// between repeated opens of a comparison. Never cache an unavailable index.
    func pullArchives(
        _ pin: PinnedPull,
        source: PullRepository,
        token: String?,
    ) async throws -> [PullArchive] {
        let key = ArchiveIndexKey(registration: source.registration, diff: pin.diff.id)
        if let cached = archiveIndexes[key] {
            return cached
        }
        let groups = try await checkedPull(
            pin.metadata.summary.id,
            source,
            token,
            on: viewerReads,
        ) {
            try $0.git.archives(pin.diff)
        }
        guard !groups.isEmpty else { return [] }
        if archiveIndexes.count >= 8, let first = archiveIndexes.keys.first {
            archiveIndexes.removeValue(forKey: first)
        }
        archiveIndexes[key] = groups
        return groups
    }
}

struct ArchiveLocation: Hashable {
    let series: String
    let directory: String

    var versions: String {
        "Plans/\(series)/review/versions/"
    }

    var root: String {
        versions + directory + "/"
    }

    init?(_ path: String) {
        let parts = path.split(separator: "/", maxSplits: 5, omittingEmptySubsequences: false)
        guard parts.count == 6, parts[0] == "Plans", !parts[1].isEmpty,
              parts[2] == "review", parts[3] == "versions",
              UUID(uuidString: String(parts[4].prefix(36))) != nil
        else { return nil }
        series = String(parts[1])
        directory = String(parts[4])
    }

    func revision(load: (String) throws -> Data) throws -> PullRevision {
        let inventory = try load(root + "inventory.json")
        let log = try load(root + "README.md")
        guard inventory.count <= PullGit.maxTextBytes, log.count <= PullGit.maxTextBytes
        else { throw Access.invalid }
        return try PullRevision(
            series: series,
            directory: directory,
            inventory: inventory,
            log: log,
        )
    }

    func group(_ files: [PullFile], objects: [String: Data]) throws -> PullArchive {
        var byPath = [Data: PullFile]()
        for file in files {
            guard let blob = file.new, byPath.updateValue(file, forKey: blob.rawPath) == nil
            else { throw Access.invalid }
        }
        func bytes(_ path: String) throws -> Data {
            guard let oid = byPath[Data(path.utf8)]?.new?.oid, let data = objects[oid]
            else { throw Access.missing }
            return data
        }
        let item = try revision(load: bytes)
        var pages = [String: String]()
        let owned = item.inputs.filter { $0.value.owner == item.id }
        guard owned.count + 2 == files.count else { throw Access.invalid }
        for (path, input) in owned {
            let physical = root + input.file
            let data = try bytes(physical)
            guard digest(data) == input.digest else { throw Access.invalid }
            if path.lowercased().hasSuffix(".md") {
                guard data.count <= PullGit.maxTextBytes else { throw Access.invalid }
                pages[path] = byPath[Data(physical.utf8)]?.id
            }
        }
        return PullArchive(
            series: series,
            id: item.id,
            title: item.title,
            created: item.created,
            fileIDs: files.map(\.id),
            pages: pages,
        )
    }
}

extension PullGit {
    /// Only group newly added, regular files. A changed or incomplete archive
    /// must remain visible in the ordinary diff. These derived groups never
    /// participate in the pinned comparison hash or replace any file marks.
    func archives(_ diff: PullDiff) throws -> [PullArchive] {
        var candidates = [ArchiveLocation: [PullFile]]()
        var oids = Set<String>()
        var remaining = 512
        for file in diff.files {
            guard let blob = file.new, let location = ArchiveLocation(blob.path)
            else { continue }
            remaining -= 1
            guard remaining >= 0 else { return [] }
            candidates[location, default: []].append(file)
            if ["A", "C"].contains(file.status), blob.mode == "100644" {
                oids.insert(blob.oid)
            }
        }
        guard !oids.isEmpty else { return [] }
        let objects: [String: Data]
        do {
            objects = try archiveObjects(Array(oids))
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            // A missing or oversized object cannot block opening the PR.
            return []
        }
        let byIdentity = Dictionary(grouping: candidates.keys) {
            $0.versions + $0.directory.prefix(36)
        }
        var groups = [PullArchive]()
        var budget = 2 * 1024 * 1024
        for (location, files) in candidates where files.allSatisfy({
            ["A", "C"].contains($0.status) && $0.new?.mode == "100644"
        }) {
            guard byIdentity[location.versions + location.directory.prefix(36)]?.count == 1
            else { continue }
            do {
                let archive = try location.group(files, objects: objects)
                budget -= try JSONEncoder().encode(archive).count
                guard budget >= 0 else { return [] }
                groups.append(archive)
            } catch {
                continue
            }
        }
        return groups.sorted {
            if $0.created != $1.created {
                return $0.created > $1.created
            }
            if $0.series != $1.series {
                return $0.series < $1.series
            }
            return $0.id < $1.id
        }
    }

    func archiveObjects(_ oids: [String]) throws -> [String: Data] {
        var result = [String: Data]()
        var remaining = 32 * 1024 * 1024
        var pending = oids[...]
        while !pending.isEmpty {
            // 24 full object IDs plus newlines fit in the 1 KiB stdin budget.
            let batch = Array(pending.prefix(24))
            pending = pending.dropFirst(batch.count)
            let data = try PullGitProcess.readBlobs(root, oids: batch)
            remaining -= data.count
            guard remaining >= 0 else { throw Access.invalid }
            var tail = data[...]
            for oid in batch {
                guard let end = tail.firstIndex(of: 10) else { throw Access.invalid }
                let header = String(decoding: tail[..<end], as: UTF8.self).split(separator: " ")
                tail = tail[(end + 1)...]
                guard header.count == 3, header[0] == oid, header[1] == "blob",
                      let length = Int(header[2]), (0 ... Self.maxImageBytes).contains(length),
                      tail.count > length, tail[tail.startIndex + length] == 10
                else { throw Access.invalid }
                result[oid] = Data(tail.prefix(length))
                tail = tail.dropFirst(length + 1)
            }
            guard tail.isEmpty else { throw Access.invalid }
        }
        return result
    }
}
