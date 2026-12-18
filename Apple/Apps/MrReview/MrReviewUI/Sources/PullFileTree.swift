import Foundation
import MrReviewAPI
import Observation

/// The tree and the rail share disclosure state for the life of a comparison.
/// Neither presentation initiates any rule, patch or image reads.
@MainActor @Observable
final class PullFileTree {
    struct Folder: Hashable {
        let name: String
        let path: String
        /// Git can put a directory in more than one run. Distinguish each
        /// occurrence so the sidebar never changes the order of the diff.
        fileprivate let firstFileID: String
    }

    enum ID: Hashable {
        case folder(Folder)
        case file(String)
    }

    struct Row: Identifiable {
        let id: ID
        let ancestors: [Folder]
        let expanded: Bool
        let file: PullFile?
        let level: PullCriticality?
        fileprivate(set) var focusCount = 0
        fileprivate(set) var criticalCount = 0
        var critical: Bool {
            criticalCount > 0
        }

        /// A guide ends on the last child of its folder. Further descendants
        /// of that child omit the guide but keep their own subtree's guides.
        fileprivate(set) var ends = IndexSet()
        private var members = Set<String>()

        var folder: Folder? {
            guard case let .folder(folder) = id else { return nil }
            return folder
        }

        var depth: Int {
            ancestors.count
        }

        var count: Int {
            file == nil ? members.count : 1
        }

        func contains(_ fileID: String) -> Bool {
            file?.id == fileID || members.contains(fileID)
        }

        /// Count only for an inspected folder, never on the scroll path.
        func reviewed(in progress: LocalProgress) -> Int {
            members.count { id in
                guard !progress.waiting(id), let file = progress.file(id) else { return false }
                return file.state == .reviewed || file.state == .acknowledged
            }
        }

        fileprivate init(folder: Folder, ancestors: [Folder], expanded: Bool) {
            id = .folder(folder)
            self.ancestors = ancestors
            self.expanded = expanded
            file = nil
            level = nil
        }

        fileprivate init(file: PullFile, ancestors: [Folder], level: PullCriticality, focus: Int) {
            id = .file(file.id)
            self.ancestors = ancestors
            expanded = false
            self.file = file
            self.level = level
            focusCount = focus
            criticalCount = level == .critical ? 1 : 0
        }

        fileprivate mutating func include(_ fileID: String, marker: ReviewTrackMarker?) {
            members.insert(fileID)
            focusCount += marker?.focusCount ?? 0
            if marker?.critical == true {
                criticalCount += 1
            }
        }
    }

    private let files: [PullFile]
    let maximumChanges: Int
    private(set) var markers = [String: ReviewTrackMarker]()
    private var toggled = Set<Folder>()
    @ObservationIgnored private lazy var paths = Self.index(files)
    @ObservationIgnored private var cache: Projection?
    @ObservationIgnored private var followedFile: String?
    private var revision = 0

    init(files: [PullFile]) {
        self.files = files
        maximumChanges = files.reduce(0) { largest, file in
            max(
                largest,
                min(file.additions ?? 0, Int.max / 2) + min(file.deletions ?? 0, Int.max / 2),
            )
        }
    }

    func ancestors(of fileID: String) -> [Folder] {
        paths[fileID] ?? []
    }

    private static func index(_ files: [PullFile]) -> [String: [Folder]] {
        var result = [String: [Folder]]()
        var previous = [Folder]()
        for file in files {
            // Swift strings can compare equal for different Git names.
            let path = file.path.utf8
            var folders = [Folder]()
            for component in path.split(separator: UInt8(ascii: "/")).dropLast() {
                if let existing = previous.dropFirst(folders.count).first,
                   existing.path.utf8.elementsEqual(path[..<component.endIndex])
                {
                    folders.append(existing)
                } else {
                    folders.append(Folder(
                        name: String(decoding: component, as: UTF8.self),
                        path: String(decoding: path[..<component.endIndex], as: UTF8.self),
                        firstFileID: file.id,
                    ))
                }
            }
            result[file.id] = folders
            previous = folders
        }
        return result
    }

    private func expanded(_ folder: Folder) -> Bool {
        // On a large review, start with the first file's path open so a long
        // run of snapshots doesn't push every other module out of sight.
        let expandAllLimit = 100
        let initiallyOpen = files.count <= expandAllLimit || files.first?.id == folder.firstFileID
        return initiallyOpen != toggled.contains(folder)
    }

    func toggle(_ folder: Folder) {
        if toggled.contains(folder) {
            toggled.remove(folder)
        } else {
            toggled.insert(folder)
        }
    }

    func reveal(_ fileID: String) {
        for folder in ancestors(of: fileID) where !expanded(folder) {
            toggle(folder)
        }
    }

    /// Switching between a pinned navigator and the sheet can remount its
    /// list. Preserve a manual collapse until the reader moves elsewhere.
    func follow(_ fileID: String?) {
        guard followedFile != fileID else { return }
        followedFile = fileID
        if let fileID, !fileID.isEmpty {
            reveal(fileID)
        }
    }

    private func marker(_ fileID: String, reader: PullReader) -> ReviewTrackMarker? {
        let count = reader.focus[fileID]?.count { $0.issue == nil } ?? 0
        let critical = reader.classification(fileID)?.level == .critical
        guard count > 0 || critical else { return nil }
        return ReviewTrackMarker(focusCount: count, critical: critical)
    }

    func refresh(_ reader: PullReader) {
        // Critical classifications are installed one at a time. On a focus
        // refresh or rule reset, revisit only files that can have a marker.
        var updated = [String: ReviewTrackMarker]()
        for fileID in Set(reader.focus.keys).union(markers.keys)
            where reader.indices[fileID] != nil
        {
            if let value = marker(fileID, reader: reader) {
                updated[fileID] = value
            }
        }
        if markers != updated {
            markers = updated
        }
        revision += 1
    }

    func refresh(_ fileID: String, reader: PullReader) {
        let value = marker(fileID, reader: reader)
        if markers[fileID] != value {
            markers[fileID] = value
        }
        revision += 1
    }

    private struct Filter: Equatable {
        let query: String
        let toggled: Set<Folder>
        let archives: Set<PullHistory.Key>
        let showEverything: Bool
        let revision: Int
    }

    private struct Projection {
        let filter: Filter
        let rows: [Row]
        let visibleFiles: Set<String>
    }

    func rows(query: String, reader: PullReader) -> [Row] {
        projection(query: query, reader: reader).rows
    }

    func visibleID(for fileID: String?, query: String, reader: PullReader) -> ID? {
        guard let fileID,
              projection(query: query, reader: reader).visibleFiles.contains(fileID)
        else { return nil }
        return .file(fileID)
    }

    private func projection(query: String, reader: PullReader) -> Projection {
        // Sample every input even on a cache hit. Following a scroll position
        // must neither rebuild the tree nor drop observation of its filters.
        let filter = Filter(
            query: query,
            toggled: toggled,
            archives: reader.openedArchives,
            showEverything: reader.showEverything,
            revision: revision,
        )
        if let cache, cache.filter == filter {
            return cache
        }
        let next = project(filter, reader: reader)
        cache = next
        return next
    }

    private func project(_ filter: Filter, reader: PullReader) -> Projection {
        let query = filter.query
        var rows = [Row]()
        var visibleFiles = Set<String>()
        var indices = [Folder: Int]()
        var lastChild = [Folder: ID]()

        func append(_ row: Row) {
            if let parent = row.ancestors.last {
                lastChild[parent] = row.id
            }
            rows.append(row)
        }

        files: for file in files {
            if query.isEmpty {
                if reader.hidesArchive(file.id) {
                    continue
                }
            } else if !file.path.localizedCaseInsensitiveContains(query),
                      file.old?.path.localizedCaseInsensitiveContains(query) != true
            {
                continue
            }
            let folders = ancestors(of: file.id)
            let marker = markers[file.id]
            for (depth, folder) in folders.enumerated() {
                let index = indices[folder] ?? rows.count
                if index == rows.count {
                    indices[folder] = index
                    append(Row(
                        folder: folder,
                        ancestors: Array(folders.prefix(depth)),
                        expanded: !query.isEmpty || expanded(folder),
                    ))
                }
                rows[index].include(file.id, marker: marker)
                if !rows[index].expanded {
                    continue files
                }
            }
            visibleFiles.insert(file.id)
            append(Row(
                file: file,
                ancestors: folders,
                level: reader.classification(file.id)?.level ?? .regular,
                focus: marker?.focusCount ?? 0,
            ))
        }
        for i in rows.indices {
            var child = rows[i].id
            for (level, parent) in rows[i].ancestors.enumerated().reversed() {
                if lastChild[parent] == child {
                    rows[i].ends.insert(level)
                }
                child = .folder(parent)
            }
        }
        return Projection(filter: filter, rows: rows, visibleFiles: visibleFiles)
    }
}
