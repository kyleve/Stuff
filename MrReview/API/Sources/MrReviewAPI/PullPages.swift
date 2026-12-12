import Foundation

public struct PullPageRequest: Codable, Hashable, Sendable {
    public let id: PullID
    public let registration: UUID
    public let comparison: String
    public let offset: Int

    public init(id: PullID, registration: UUID, comparison: String, offset: Int) {
        self.id = id
        self.registration = registration
        self.comparison = comparison
        self.offset = offset
    }
}

public enum PullPageError: Error {
    case incomplete
}

/// The immutable manifest determines both page order and total. A moved PR
/// gets a separate comparison and cannot supply the next page of this one.
public struct PullFilePage: Codable, Sendable {
    public let request: PullPageRequest
    public let total: Int
    public let files: [PullFile]

    public init(request: PullPageRequest, manifest: [PullFile]) throws {
        guard request.offset >= 0, request.offset < manifest.count ||
            (request.offset == 0 && manifest.isEmpty) else { throw PullPageError.incomplete }
        self.request = request
        total = manifest.count
        // Bound row count and path payload. Budget for JSON escaping and
        // base64 raw paths below the client's 32 MiB response ceiling.
        var remaining = 4 * 1024 * 1024
        var page = [PullFile]()
        for file in manifest.dropFirst(request.offset).prefix(256) {
            for blob in [file.old, file.new].compactMap(\.self) {
                remaining -= 6 * blob.path.utf8.count + 3 * blob.rawPath.count
            }
            if remaining < 0 {
                guard !page.isEmpty else { throw PullPageError.incomplete }
                break
            }
            page.append(file)
        }
        files = page
    }
}

/// Keep the partial result distinct from a complete review. Only the first
/// page needs to load plan associations or describe the PR and its stack.
public struct PullReviewStart: Codable, Sendable {
    public let repository: PullRepository
    public let metadata: PullMetadata
    public let base: String
    public let mergeBase: String
    public let head: String
    public let focus: [PullFocus]
    public let plans: [PullPlan]
    public let archives: [PullArchive]?
    public let page: PullFilePage

    public init(_ review: PullReview) throws {
        repository = review.repository
        metadata = review.metadata
        base = review.diff.base
        mergeBase = review.diff.mergeBase
        head = review.diff.head
        focus = review.focus
        plans = review.plans
        archives = review.archives
        let request = PullPageRequest(
            id: metadata.summary.id,
            registration: repository.registration,
            comparison: review.diff.id,
            offset: 0,
        )
        page = try PullFilePage(request: request, manifest: review.diff.files)
    }
}

public struct PullInventory: Sendable {
    private let start: PullReviewStart
    private var files = [PullFile]()
    private var seen = Set<String>()

    public init(_ start: PullReviewStart) throws {
        self.start = start
        guard start.metadata.summary.base == start.base,
              start.metadata.summary.head == start.head
        else {
            throw PullPageError.incomplete
        }
        try append(start.page)
    }

    private var expected: PullPageRequest {
        PullPageRequest(
            id: start.metadata.summary.id,
            registration: start.repository.registration,
            comparison: start.page.request.comparison,
            offset: files.count,
        )
    }

    public var next: PullPageRequest? {
        files.count < start.page.total ? expected : nil
    }

    public mutating func append(_ page: PullFilePage) throws {
        guard page.request == expected, page.total == start.page.total,
              page.total >= files.count, page.files.count <= page.total - files.count,
              !page.files.isEmpty || page.total == 0 else { throw PullPageError.incomplete }
        let ids = Set(page.files.map(\.id))
        guard ids.count == page.files.count,
              seen.isDisjoint(with: ids) else { throw PullPageError.incomplete }
        seen.formUnion(ids)
        files += page.files
    }

    public func review() throws -> PullReview {
        guard next == nil else { throw PullPageError.incomplete }
        let diff = PullDiff(
            id: start.page.request.comparison,
            base: start.base,
            mergeBase: start.mergeBase,
            head: start.head,
            files: files,
        )
        return PullReview(
            repository: start.repository,
            metadata: start.metadata,
            diff: diff,
            focus: start.focus,
            plans: start.plans,
            archives: start.archives,
        )
    }
}
