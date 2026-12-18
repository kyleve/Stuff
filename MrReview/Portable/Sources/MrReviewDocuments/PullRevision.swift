import Foundation

/// A comparison may contain only one added revision of a longer history.
/// Check the identity, map and change log that describe its files. This is
/// only a presentation hint. Publication still verifies the complete archive.
public struct PullRevision: Sendable {
    public struct Input: Sendable {
        public let owner: String
        public let file: String
        public let digest: String
    }

    public let series: String
    public let id: String
    public let title: String
    public let created: Date
    public let inputs: [String: Input]

    public init(series: String, directory: String, inventory: Data, log: Data) throws {
        let item = try RevisionEntry.decode(inventory)
        try RevisionEntry.validateLabel(item.title)
        try RevisionEntry.validateLabel(item.author)
        let owners = Set(item.order)
        let paths = item.inputs.map(\.path)
        guard Checkout.isSeries(series), item.series.utf8.elementsEqual(series.utf8),
              directory == RevisionEntry.name(id: item.id, title: item.title),
              item.order.last == item.id, owners.count == item.order.count,
              owners.allSatisfy(RevisionEntry.validID),
              item.parents == Set(item.parents).sorted(),
              item.parents.allSatisfy({ $0 != item.id && owners.contains($0) }),
              item.parents.isEmpty == (item.order.count == 1),
              item.base.map(item.parents.contains) ?? item.parents.isEmpty,
              paths.count <= SeriesMap.maxInputs, Set(paths).sorted() == paths,
              paths.contains("README.md"),
              item.digest == SeriesMap.digest(item.inputs.map { ($0.path, $0.digest) }, issues: []),
              Identity.digest(log) == item.logDigest,
              log.starts(with: "# \(item.title)\n\n- Revision \(item.id)\n".utf8)
        else { throw DocumentError.invalid("Invalid revision inventory or log.") }

        var inputs = [String: Input]()
        for input in item.inputs {
            _ = try FileTree.components(input.path)
            guard owners.contains(input.owner), input.digest.utf8.count == 64,
                  input.digest.utf8
                      .allSatisfy({ (48 ... 57).contains($0) || (97 ... 102).contains($0) }),
                  input.path.lowercased().hasSuffix(".md") || Reference.mediaType(input.path) != nil
            else { throw DocumentError.invalid("Invalid revision input.") }
            inputs["Plans/\(series)/" + input.path] = Input(
                owner: input.owner,
                file: input.file,
                digest: input.digest,
            )
        }
        self.series = series
        id = item.id
        title = item.title
        created = item.created
        self.inputs = inputs
    }
}
