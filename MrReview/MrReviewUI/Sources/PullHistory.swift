import Foundation
import MrReviewAPI

/// Only bundles verified by the mini may leave the ordinary list. Keep Git
/// identities and order intact for exact links, progress, search and raw diffs.
struct PullHistory {
    struct Key: Hashable {
        let series: String
        let revision: String

        init(_ archive: PullArchive) {
            series = archive.series
            revision = archive.id
        }
    }

    let revisions: [PullArchive]
    private(set) var first: String?
    private var owners = [String: PullArchive]()
    private var paths = [String: String]()

    init(_ review: PullReview) {
        revisions = (review.archives ?? []).sorted { $0.created > $1.created }
        for revision in revisions {
            for file in revision.fileIDs {
                owners[file] = revision
            }
            for (path, file) in revision.pages {
                paths[file] = path
            }
        }
        first = review.diff.files.first { owners[$0.id] != nil }?.id
    }

    subscript(file: String) -> PullArchive? {
        owners[file]
    }

    func path(_ file: String) -> String? {
        paths[file]
    }

    var count: Int {
        owners.count
    }
}

extension PullReader {
    func hidesArchive(_ id: String) -> Bool {
        guard let owner = historyFiles[id], !showEverything,
              !openedArchives.contains(PullHistory.Key(owner)),
              focus[id]?.contains(where: { $0.issue == nil }) != true,
              !isSettings(id), classification(id)?.level != .critical,
              section(id)?.ruleFailure == nil
        else { return false }
        return true
    }

    func toggleArchive(_ archive: PullArchive) {
        let key = PullHistory.Key(archive)
        if !openedArchives.insert(key).inserted {
            openedArchives.remove(key)
        }
        leaveLinkedPosition()
        for id in archive.fileIDs {
            rebuild(id)
        }
    }

    func archiveName(_ file: PullFile) -> String? {
        guard let archive = historyFiles[file.id] else { return nil }
        if let path = historyFiles.path(file.id) {
            return String(path.dropFirst(("Plans/" + archive.series + "/").count))
        }
        if file.path.contains("/files/") {
            return file.path.components(separatedBy: "/files/").dropFirst()
                .joined(separator: "/files/")
        }
        return SidebarFileNames.name(file.path) == "README.md" ? "Revision log" : SidebarFileNames
            .name(file.path)
    }

    func displayPath(_ file: PullFile) -> String {
        guard let archive = historyFiles[file.id] else { return file.path }
        return "\(archive.title) · \(archiveName(file) ?? file.path)"
    }
}
