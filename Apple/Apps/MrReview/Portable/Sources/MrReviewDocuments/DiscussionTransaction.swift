import CArchive
import Foundation
import MrReviewAPI
#if canImport(Darwin)
    import Darwin
#else
    import Glibc
#endif

extension FileTree {
    func syncDirectory() throws {
        guard fsync(descriptor) == 0
        else { throw DiscussionError.damaged("Cannot synchronize review directory.") }
    }

    func removeFile(_ name: String) throws {
        guard Self.component(name), unlinkat(descriptor, name, 0) == 0 else {
            throw DiscussionError.damaged("Cannot remove saved transaction file.")
        }
    }

    func durableDirectory(_ name: String) throws -> FileTree {
        let child = try createDirectory(name, exclusive: false)
        try syncDirectory()
        return child
    }

    func exchange(_ name: String, into destination: FileTree, as entry: String) throws {
        guard Self.component(name), Self.component(entry),
              mr_exchange(descriptor, name, destination.descriptor, entry) == 0
        else {
            throw DiscussionError
                .conflict("Cannot exchange review files. Keep the same checkout and filesystem.")
        }
    }

    func fileDigest(_ name: String) throws -> String? {
        guard try exists(name, directory: false) else { return nil }
        return try Identity.digest(read(name, limit: SeriesMap.maxFile))
    }
}

/// Keep this intent in Git administration storage across app resets. The key
/// deliberately excludes the branch, so switching branches cannot hide a swap.
struct DiscussionIntent: Codable {
    let registration: String
    let directoryID: String
    let folder: String
    let file: String
    let stageID: String
    let previous: String?
    let replacement: String

    var stage: String {
        "mr-review-write-" + stageID
    }
}

/// A transaction holds the series directory descriptor (and flock) for its
/// lifetime. External editors need not honor that lock. Exchange retains the
/// actual displaced bytes, so even a successful syscall can expose a conflict.
final class DiscussionTransaction {
    private let library: PlanLibrary
    private let series: String
    let root: FileTree
    let admin: FileTree
    let registration: String
    let journal: String

    init(library: PlanLibrary, series: String, maintenance: Bool = false) throws {
        self.library = library
        self.series = series
        root = try library.directory(series: series)
        admin = try FileTree(root: library.checkout.git)
        registration = try Identity.key([library.checkoutIdentity, series, root.identity()])
        journal = "mr-review-intent-" + Identity.key([series])
        try root.lockSeries()
        if !maintenance {
            try library.requireAvailable(series: series)
        }
        try verify()
        if try admin.exists(journal, directory: false) {
            let data = try admin.read(journal, limit: 8192)
            let intent = try JSONDecoder().decode(DiscussionIntent.self, from: data)
            guard try discussionJSON(intent) == data else { throw conflict }
            _ = try reconcile(intent)
        }
    }

    deinit {
        // An unrelated concurrent Git spawn can inherit this descriptor until
        // exec closes it. Explicit unlock prevents a retry from seeing that lock
        // after the owning transaction has already returned.
        mr_unlock_directory(root.descriptor)
    }

    private var conflict: DiscussionError {
        .damaged(
            "Uncertain discussion save. Preserve both histories and inspect \(journal) in the worktree’s Git directory before retrying.",
        )
    }

    func verify() throws {
        guard try library.seriesIdentity(series: series) == registration,
              try FileTree(root: library.checkout.git).identity() == admin.identity()
        else { throw conflict }
    }

    private func destination(_ intent: DiscussionIntent) throws -> FileTree {
        try verify()
        guard intent.registration == registration, RevisionEntry.validID(intent.stageID),
              ["threads", "guidance", "evidence", "checks"].contains(intent.folder),
              FileTree.component(intent.file) else { throw conflict }
        let directory = try root.directory("review/" + intent.folder)
        guard try directory.identity() == intent.directoryID else { throw conflict }
        return directory
    }

    /// An untouched pair can be discarded and retried under fresh authorization.
    /// Never resume a write on behalf of a grant that might have been revoked.
    private func reconcile(_ intent: DiscussionIntent) throws -> Bool {
        let directory = try destination(intent)
        let target = try directory.fileDigest(intent.file)
        let displaced = try admin.fileDigest(intent.stage)
        let installed = target == intent.replacement && displaced == intent.previous
        guard installed || (target == intent.previous && displaced == intent.replacement)
        else { throw conflict }
        try directory.syncDirectory()
        try admin.syncDirectory()
        _ = try destination(intent)
        guard try directory.fileDigest(intent.file) == target,
              try admin.fileDigest(intent.stage) == displaced
        else {
            throw conflict
        }
        try admin.removeFile(journal)
        try admin.syncDirectory()
        if displaced != nil {
            try admin.removeFile(intent.stage)
        }
        return installed
    }

    func install(
        folder: String,
        file: String,
        previous: String?,
        bytes: Data,
        authorize: () throws -> Void,
    ) throws {
        try verify()
        let directory = try root.durableDirectory("review").durableDirectory(folder)
        let intent = try DiscussionIntent(
            registration: registration,
            directoryID: directory.identity(),
            folder: folder,
            file: file,
            stageID: UUID().uuidString.lowercased(),
            previous: previous,
            replacement: Identity.digest(bytes),
        )
        try admin.writeNew(intent.stage, bytes: bytes)
        let temporary = intent.stage + ".intent"
        try admin.writeNew(temporary, bytes: discussionJSON(intent))
        try admin.syncDirectory()
        do {
            try authorize()
            _ = try destination(intent)
            guard try directory.fileDigest(file) == previous else {
                throw DiscussionError.conflict("The review file changed. Reload before saving.")
            }
        } catch {
            // No exchange was attempted. Do not leave rejected private text in
            // Git administration storage after an ordinary authorization error.
            try admin.removeFile(temporary)
            try admin.removeFile(intent.stage)
            try admin.syncDirectory()
            throw error
        }
        try admin.install(temporary, into: admin, as: journal)
        try admin.syncDirectory()
        if previous == nil {
            try admin.install(intent.stage, into: directory, as: file)
        } else {
            try admin.exchange(intent.stage, into: directory, as: file)
        }
        guard try reconcile(intent) else { throw conflict }
    }
}
