import CryptoKit
import Foundation
import MrReviewDocuments

/// An advisory about live plan and discussion bytes. This is deliberately
/// narrower than publication verification, which also checks named history,
/// evidence, claims, parents and the remote. Never use this for clearance.
struct InboxPlanChanges {
    private var blobs = [Data: String]()

    init(checkout: URL) throws {
        let tree = ReviewTree(checkout: checkout, series: "")
        let head = try tree.git("rev-parse", "--revs-only", "HEAD")
        let commit = String(decoding: head, as: UTF8.self).trimmingCharacters(in: .newlines)
        if commit.isEmpty {
            return
        }
        let listing = try tree.git("ls-tree", "-rz", commit, "--", ":(literal)Plans/")
        for entry in listing.split(separator: 0) {
            let parts = entry.split(separator: 9, maxSplits: 1)
            guard parts.count == 2,
                  let oid = parts[0].split(separator: 32).last else { throw Access.invalid }
            blobs[Data(parts[1])] = String(decoding: oid, as: UTF8.self)
        }
    }

    func differs(_ inputs: InboxPlanInputs, series: String) -> Bool {
        for (path, bytes) in inputs.files {
            guard let expected = blobs[Data("Plans/\(series)/\(path)".utf8)] else { return true }
            let header = Data("blob \(bytes.count)\0".utf8)
            // Match Git's object format. This comparison never grants trust.
            let actual = expected
                .count == 40 ? hex(Insecure.SHA1.hash(data: header + bytes)) :
                digest(header + bytes)
            if actual != expected {
                return true
            }
        }
        return false
    }
}
