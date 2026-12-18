import Foundation

extension PlanLibrary {
    /// Clearance can cite repository files outside the plan. Keep those reads
    /// under the same descriptor and size limits as plan attachments.
    public func reviewSource(path: String) throws -> Data {
        guard try FileTree.components(path)
            .allSatisfy({ $0.caseInsensitiveCompare(".git") != .orderedSame })
        else {
            throw DocumentError.invalid("Git metadata cannot be a review source.")
        }
        let parts = try FileTree.components(path)
        let series = parts.count > 1 && parts[0].lowercased() == "plans" && Checkout
            .isSeries(parts[1]) ? parts[1] : nil
        try checkout.verify()
        if let series {
            try requireAvailable(series: series)
        }
        let bytes = try checkout.directory.read(path, limit: SeriesMap.maxFile)
        if let series {
            try requireAvailable(series: series)
        }
        try checkout.verify()
        return bytes
    }

    /// Detect a changed or missing claim even when Git's index did not move.
    /// Hash the actual bytes so same-size edits with restored timestamps count.
    public func claimInventory(series: String) throws -> [String: String] {
        let root = try directory(series: series)
        guard try root.exists("review", directory: false) else { return [:] }
        let review = try root.directory("review")
        guard try review.exists("checks", directory: false) else { return [:] }
        let checks = try review.directory("checks")
        let names = try checks.children()
        var inventory: [String: String] = [:]
        for name in names {
            let bytes = try checks.read(name, limit: RevisionEntry.metadataLimit)
            inventory["review/checks/" + name] = Identity.digest(bytes)
        }
        guard try directory(series: series).directory("review/checks").identity() == checks
            .identity(),
            try checks.children() == names
        else {
            throw DocumentError.invalid("Review checks changed while inspecting their contents.")
        }
        return inventory
    }

    public func claimFingerprint(series: String) throws -> String {
        let inventory = try claimInventory(series: series)
        return Identity.key(inventory.keys.sorted().flatMap { [$0, inventory[$0] ?? ""] })
    }

    /// Validate every record, even after a match. Visiting one at a time
    /// avoids retaining the entire history while looking for references.
    public func inspectClaims(series: String, visit: (ClearanceClaim) throws -> Void) throws {
        let root = try directory(series: series)
        _ = try ClearanceClaim.checkHistory(root: root, series: series, visit: visit)
        guard try directory(series: series).identity() == root.identity() else {
            throw DocumentError.invalid("The series changed while inspecting its checks.")
        }
    }
}
