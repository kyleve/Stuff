import Foundation

/// A named plan revision at the comparison head. Only verified, added files
/// may be grouped in History. The complete Git inventory stays unchanged.
public struct PullArchive: Codable, Hashable, Sendable {
    public let series: String
    public let id: String
    public let title: String
    public let created: Date
    public let fileIDs: [String]
    public let pages: [String: String]

    public init(
        series: String,
        id: String,
        title: String,
        created: Date,
        fileIDs: [String],
        pages: [String: String],
    ) {
        self.series = series
        self.id = id
        self.title = title
        self.created = created
        self.fileIDs = fileIDs
        self.pages = pages
    }
}

/// One exact side of a changed Markdown file. Logical paths include the
/// repository prefix even for source files stored in a named plan revision.
public struct PullMarkdown: Codable, Hashable, Sendable {
    public let page: ReviewDocument
    public let source: String
    /// Logical repository path to changed file ID on this side of the comparison.
    public let links: [String: String]
    /// Page-scoped image or diagram ID to logical repository path.
    public let assets: [String: String]

    public init(
        page: ReviewDocument,
        source: String,
        links: [String: String],
        assets: [String: String],
    ) {
        self.page = page
        self.source = source
        self.links = links
        self.assets = assets
    }
}
