import Foundation
import MrReviewAPI

extension ClearanceClaim {
    static func read(directory: FileTree, name: String, series: String) throws -> Self {
        let bytes = try directory.read(name, limit: RevisionEntry.metadataLimit)
        let claim = try JSONDecoder().decode(Self.self, from: bytes)
        guard claim.series == series, RevisionEntry.validID(claim.id), name == claim.id + ".json",
              ["signOff", "completion"].contains(claim.decision),
              try claim.encoded() == bytes
        else {
            throw DiscussionError.damaged("Invalid check record \(name).")
        }
        return claim
    }

    static func checkHistory(
        root: FileTree,
        series: String,
        visit: (ClearanceClaim) throws -> Void = { _ in },
    ) throws -> Bool {
        guard try root.exists("review", directory: false) else { return false }
        let review = try root.directory("review")
        guard try review.exists("checks", directory: false) else { return false }
        let checks = try review.directory("checks")
        for name in try checks.children() {
            try visit(read(directory: checks, name: name, series: series))
        }
        return true
    }
}

extension PlanLibrary {
    /// Compare only a newly introduced claim to this exported tree. Older claims
    /// survive later discussions and revisions as historical evidence.
    public static func checkClaim(root: URL, series: String, id: String) throws {
        guard Checkout.isSeries(series), RevisionEntry.validID(id) else {
            throw DiscussionError.invalid("Choose a series and claim UUID.")
        }
        let directory = try FileTree(root: root).directory("Plans/" + series)
        let checks = try directory.directory("review/checks")
        let claim = try ClearanceClaim.read(directory: checks, name: id + ".json", series: series)
        var paths: Set<String> = []
        func collect(_ folder: FileTree, prefix: String) throws {
            for name in try folder.children() where name != "review" {
                let path = prefix + name
                _ = try FileTree.components(path)
                if try folder.isRegular(name) {
                    guard paths.insert(path).inserted, paths.count <= 65536 else {
                        throw DiscussionError.damaged("Duplicate or excessive export paths.")
                    }
                } else {
                    try collect(folder.directory(name), prefix: path + "/")
                }
            }
        }
        try collect(directory, prefix: "")
        let snapshot = try SeriesMap.read(paths: paths) { try directory.read($0, limit: $1) }
        let scope = try ReviewScope(
            series: series,
            registration: "",
            root: directory,
            snapshot: snapshot,
        )
        try claim.validate(in: scope)
    }
}
