import Foundation
import MrReviewAPI
import MrReviewDocuments

/// Persist both opaque IDs. A login or repository name can be recycled.
struct EnabledRepository: Codable, Equatable, Sendable {
    let source: PullRepository
    let viewerID: String
}

struct GitHubPulls: Sendable {
    struct AccountChanged: Error {}
    struct StackUnavailable: Error {}

    enum Request {
        case read(EnabledRepository?)
        case delivery
    }

    /// gh also exits nonzero for a missing optional stack field. Only this
    /// specific failure can retry without outlines. Access errors take priority.
    private static func stackUnavailable(_ result: [String: Any]) -> Bool {
        guard let errors = result["errors"] as? [[String: Any]],
              !errors.isEmpty else { return false }
        return errors.allSatisfy { error in
            let fields = (error["path"] as? [Any])?.compactMap { $0 as? String } ?? []
            let details = error["extensions"] as? [String: Any]
            return fields.contains("outline") || details?["fieldName"] as? String == "stack"
        }
    }

    let invoke: @Sendable ([String]) throws -> Data

    init(invoke: @escaping @Sendable ([String]) throws -> Data = ReviewProcess.pullRequest) {
        self.invoke = invoke
    }

    private struct Envelope: Decodable {
        struct Problem: Decodable {}
        let data: Result?
        let errors: [Problem]?
    }

    private struct Result: Decodable {
        struct Viewer: Decodable {
            let id: String
            let login: String
        }

        struct Repository: Decodable {
            let id: String
            let nameWithOwner: String
            let pullRequests: Page<Pull>?
            let pullRequest: Pull?
        }

        let viewer: Viewer
        let repository: Repository
    }

    private struct Page<Node: Decodable>: Decodable {
        struct Info: Decodable {
            let hasNextPage: Bool
            let endCursor: String?
        }

        let totalCount: Int
        let nodes: [Node]
        let pageInfo: Info
    }

    private struct Pull: Decodable {
        struct Repository: Decodable {
            let id: String
        }

        let repository: Repository
        let number: Int
        let title: String
        let state: String
        let isDraft: Bool
        let createdAt: Date?
        let changedFiles: Int?
        let additions: Int?
        let deletions: Int?
        let baseRefName: String
        let headRefName: String
        let baseRefOid: String
        let headRefOid: String
        let body: String
        let stack: Stack?
        let outline: Outline?
        struct Timeline: Decodable {
            struct Event: Decodable { let id: String }
            let nodes: [Event]
        }

        let timelineItems: Timeline?

        var changeTotals: PullChangeCounts? {
            guard let changedFiles, let additions, let deletions,
                  changedFiles >= 0, additions >= 0, deletions >= 0 else { return nil }
            return PullChangeCounts(
                categories: [],
                total: PullChangeCount(
                    category: "Total",
                    files: changedFiles,
                    additions: additions,
                    deletions: deletions,
                    binary: nil,
                ),
            )
        }

        func summary(in source: PullRepository) throws -> PullSummary {
            guard repository.id == source.id, number > 0, !baseRefName.isEmpty,
                  !headRefName.isEmpty,
                  ["OPEN", "CLOSED", "MERGED"].contains(state),
                  [baseRefOid, headRefOid].allSatisfy({ oid in
                      oid.utf8.count == 40 && oid.utf8.allSatisfy {
                          (48 ... 57).contains($0) || (97 ... 102).contains($0)
                      }
                  })
            else { throw Access.stale }
            return PullSummary(
                id: PullID(repository: source.name, number: number),
                title: title,
                baseRef: baseRefName,
                headRef: headRefName,
                base: baseRefOid,
                head: headRefOid,
                draft: isDraft,
                state: state,
                bodyDigest: digest(Data(body.utf8)),
            )
        }
    }

    /// The catalog already has each open PR's title, body and refs. Ask for
    /// just the ordered identities here so a stack does not repeat every body
    /// once per member. Larger or partially closed stacks use the paged reader.
    private struct Outline: Decodable, Equatable {
        struct Entries: Decodable, Equatable {
            struct Entry: Decodable, Equatable {
                struct Member: Decodable, Equatable {
                    struct Repository: Decodable, Equatable { let id: String }
                    let number: Int
                    let repository: Repository
                }

                let position: Int
                let pullRequest: Member
            }

            let totalCount: Int
            let nodes: [Entry]
        }

        let id: String
        let entries: Entries
    }

    private struct Stack: Decodable {
        struct Entry: Decodable {
            let position: Int
            let pullRequest: Pull
        }

        let id: String
        let entries: Page<Entry>
    }

    private static let fields = """
    repository { id } number title body state isDraft baseRefName headRefName baseRefOid headRefOid
    """
    private static let pagination = "totalCount pageInfo { hasNextPage endCursor }"

    static func validate(_ name: String) throws {
        guard PullID.validRepository(name) else { throw Access.invalid }
    }

    private func request(
        name: String,
        expected: EnabledRepository?,
        fields: String,
        paged: Bool = false,
        after: String? = nil,
    ) throws -> Result {
        try Self.validate(name)
        let parts = name.split(separator: "/")
        let arguments = paged ? ", $after: String" : ""
        let query = """
        query($owner: String!, $name: String!\(arguments)) {
          viewer { id login }
          repository(owner:$owner,name:$name) { id nameWithOwner \(fields) }
        }
        """
        var args = [
            "gh",
            "api",
            "--hostname",
            "github.com",
            "graphql",
            "-f",
            "query=\(query)",
            "-f",
            "owner=\(parts[0])",
            "-f",
            "name=\(parts[1])",
        ]
        if let after {
            args += ["-f", "after=\(after)"]
        }
        let bytes = try invoke(args)
        try Self.checkAccess(bytes, for: .read(expected))
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let response = try decoder.decode(Envelope.self, from: bytes)
        guard response.errors?.isEmpty != false, let result = response.data,
              !result.repository.id.isEmpty, !result.viewer.id.isEmpty,
              !result.viewer.login.isEmpty
        else { throw Access.unavailable }
        if let expected {
            guard result.viewer.id == expected.viewerID,
                  result.viewer.login == expected.source.account
            else { throw AccountChanged() }
            guard result.repository.id == expected.source.id,
                  result.repository.nameWithOwner == expected.source.name
            else { throw Access.denied }
        }
        guard result.repository.nameWithOwner.lowercased() == name.lowercased()
        else { throw Access.denied }
        return result
    }

    /// A new viewer can lose access to the queried repository. Check the
    /// identity first, since that change affects other repositories too.
    static func checkAccess(_ bytes: Data, for request: Request) throws {
        guard let result = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any]
        else { return }
        if case let .read(expected?) = request, let data = result["data"] as? [String: Any] {
            /// A nested field may have failed, leaving enough evidence to
            /// identify the viewer or repository but no decodable pull request.
            func changed(_ object: String, _ field: String, from original: String) -> Bool {
                guard let fields = data[object] as? [String: Any],
                      let value = fields[field] as? String, !value.isEmpty else { return false }
                return value != original
            }
            if changed("viewer", "id", from: expected.viewerID) ||
                changed("viewer", "login", from: expected.source.account)
            {
                throw AccountChanged()
            }
            if changed("repository", "id", from: expected.source.id) ||
                changed("repository", "nameWithOwner", from: expected.source.name)
            {
                throw Access.denied
            }
        }
        if denied(result, for: request) {
            throw Access.denied
        }
        switch request {
            case .read:
                if stackUnavailable(result) {
                    throw StackUnavailable()
                }
            case .delivery:
                if let errors = result["errors"] as? [[String: Any]], !errors.isEmpty {
                    throw Access.unavailable
                }
        }
    }

    static func denied(_ bytes: Data) -> Bool {
        guard let result = try? JSONSerialization.jsonObject(with: bytes) as? [String: Any]
        else { return false }
        return denied(result, for: .read(nil))
    }

    /// Outages, rate limits and unknown failures do not establish denial.
    private static func denied(_ result: [String: Any], for request: Request) -> Bool {
        if let message = result["message"] as? String,
           ["Bad credentials", "Requires authentication"].contains(message)
        {
            return true
        }
        return (result["errors"] as? [[String: Any]])?.contains { error in
            let type = error["type"] as? String
            if type == "FORBIDDEN" {
                // All delivery mutations alias their write to "result". A
                // refusal to write still allows reading and reconciling it.
                let root = (error["path"] as? [Any])?.first as? String
                switch request {
                    case .read: return root != "result"
                    case .delivery: return root == "repository" || root == "viewer"
                }
            }
            return type == "UNAUTHORIZED" ||
                (type == "NOT_FOUND" && error["path"] as? [String] == ["repository"])
        } == true
    }

    func identify(_ name: String) throws -> EnabledRepository {
        let result = try request(name: name, expected: nil, fields: "")
        return EnabledRepository(source: PullRepository(
            id: result.repository.id,
            name: result.repository.nameWithOwner,
            account: result.viewer.login,
            registration: UUID(),
        ), viewerID: result.viewer.id)
    }

    private func collect<Node>(_ fetch: (String?) throws -> Page<Node>) throws -> [Node] {
        var cursor: String?
        var seen = Set<String>()
        var total: Int?
        var all: [Node] = []
        while true {
            try Task.checkCancellation()
            let page = try fetch(cursor)
            if let total, total != page.totalCount {
                throw Access.stale
            }
            total = page.totalCount
            all += page.nodes
            if !page.pageInfo.hasNextPage {
                guard all.count == page.totalCount else { throw Access.stale }
                return all
            }
            guard !page.nodes.isEmpty, all.count < page.totalCount,
                  let next = page.pageInfo.endCursor, !next.isEmpty, seen.insert(next).inserted
            else { throw Access.stale }
            cursor = next
        }
    }

    /// The latest close survives a close/reopen between polls, even when both
    /// tips are identical. Never accept an edit from the previous lifetime.
    private static let closure = "timelineItems(last:1,itemTypes:[CLOSED_EVENT]) { nodes { ... on ClosedEvent { id } } }"

    struct RuleStatus: Equatable, Sendable {
        let summary: PullSummary
        let closure: String?
    }

    func ruleStatus(_ enabled: EnabledRepository, number: Int) throws -> RuleStatus {
        guard number > 0 else { throw Access.invalid }
        let fields = "pullRequest(number:\(number)) { \(Self.fields) \(Self.closure) }"
        let result = try request(name: enabled.source.name, expected: enabled, fields: fields)
        guard let pull = result.repository.pullRequest, pull.number == number,
              let timeline = pull.timelineItems,
              timeline.nodes.count <= 1 else { throw Access.unavailable }
        return try RuleStatus(
            summary: pull.summary(in: enabled.source),
            closure: timeline.nodes.first?.id,
        )
    }

    struct Inventory: Sendable {
        let lifetimes: [Int: RuleStatus]
        let pulls: [PullSummary]
        let associations: PullAssociations
        let creationDates: [Int: Date]
        let details: [Int: PullListDetails]
        let metadata: [Int: PullMetadata]
    }

    func open(_ enabled: EnabledRepository) throws -> Inventory {
        do {
            return try inventory(enabled, includeOutline: true)
        } catch is StackUnavailable {
            return try inventory(enabled, includeOutline: false)
        }
    }

    private func inventory(_ enabled: EnabledRepository, includeOutline: Bool) throws -> Inventory {
        let outline = """
        outline: stack {
          id entries(first:100) {
            totalCount nodes { position pullRequest { number repository { id } } }
          }
        }
        """
        let fields = """
        pullRequests(first:100,after:$after,states:OPEN,orderBy:{field:CREATED_AT,direction:DESC}) {
          \(Self.pagination) nodes {
            \(Self.fields) createdAt changedFiles additions deletions
            \(Self.closure) \(includeOutline ? outline : "")
          }
        }
        """
        let pulls: [Pull] = try collect { cursor in
            let result = try request(
                name: enabled.source.name,
                expected: enabled,
                fields: fields,
                paged: true,
                after: cursor,
            )
            guard let page = result.repository.pullRequests else { throw Access.unavailable }
            return page
        }
        let rows = try pulls.map { try $0.summary(in: enabled.source) }
        guard rows.allSatisfy({ $0.state == "OPEN" }), Set(rows.map(\.id)).count == rows.count
        else { throw Access.stale }
        // Keep listing details and creation dates outside pinned metadata, whose
        // encoded bytes identify comparisons, drafts and saved progress.
        var creationDates = [Int: Date]()
        var lifetimes = [Int: RuleStatus]()
        for (pull, row) in zip(pulls, rows) {
            creationDates[pull.number] = pull.createdAt
            if let events = pull.timelineItems?.nodes {
                lifetimes[pull.number] = RuleStatus(summary: row, closure: events.first?.id)
            }
        }
        let metadata = includeOutline
            ? catalogMetadata(pulls, lifetimes: lifetimes, source: enabled.source)
            : [:]
        var associations = PullAssociations()
        var details = [Int: PullListDetails]()
        for (pull, row) in zip(pulls, rows) {
            let description = PullDescription(pull.body)
            associations.merge(description.associations(id: row.id)) { $0.union($1) }
            // GitHub can count LFS pointers as text. Retain a valid category
            // breakdown even when its line totals differ from GitHub's.
            details[pull.number] = PullListDetails(
                changes: description.changeCounts ?? pull.changeTotals,
                stack: metadata[pull.number]?.stack.map(\.id.number) ?? [],
                focus: description.focusAreas,
                focusCount: description.focusCount,
            )
        }
        return Inventory(
            lifetimes: lifetimes,
            pulls: rows,
            associations: associations,
            creationDates: creationDates,
            details: details,
            metadata: metadata,
        )
    }

    private func catalogMetadata(
        _ pulls: [Pull],
        lifetimes: [Int: RuleStatus],
        source: PullRepository,
    ) -> [Int: PullMetadata] {
        let byNumber = Dictionary(uniqueKeysWithValues: pulls.map { ($0.number, $0) })
        let claimed = Set(pulls.flatMap { pull in
            pull.outline?.entries.nodes.map(\.pullRequest.number) ?? []
        })
        var metadata = [Int: PullMetadata]()
        for pull in pulls {
            // Two pages may disagree even about whether a PR is stacked.
            guard pull.outline != nil || !claimed.contains(pull.number),
                  let summary = lifetimes[pull.number]?.summary,
                  let stack = catalogStack(
                      pull,
                      pulls: byNumber,
                      rows: lifetimes,
                      source: source,
                  )
            else { continue }
            metadata[pull.number] = PullMetadata(
                summary: summary,
                body: pull.body,
                stack: stack,
                issue: nil,
            )
        }
        return metadata
    }

    /// Pages can straddle a restack. Only prepare a current comparison if
    /// every member independently reports the same complete chain. Otherwise
    /// opening the PR takes the existing targeted path with its own rechecks.
    private func catalogStack(
        _ pull: Pull,
        pulls: [Int: Pull],
        rows: [Int: RuleStatus],
        source: PullRepository,
    ) -> [PullSummary]? {
        guard let outline = pull.outline else { return [] }
        guard !outline.id.isEmpty, outline.entries.totalCount == outline.entries.nodes.count
        else { return nil }
        var seen = Set<Int>()
        var members = [PullSummary]()
        for entry in outline.entries.nodes.sorted(by: { $0.position < $1.position }) {
            let number = entry.pullRequest.number
            guard entry.position == members.count + 1, entry.pullRequest.repository.id == source.id,
                  seen.insert(number).inserted, pulls[number]?.outline == outline,
                  let row = rows[number]?.summary,
                  members.last == nil || members.last?.headRef == row.baseRef
            else { return nil }
            members.append(row)
        }
        return seen.contains(pull.number) ? members : nil
    }

    private struct Membership: Equatable {
        let stackID: String
        let members: [PullSummary]
    }

    private func membership(
        _ enabled: EnabledRepository,
        target: PullSummary,
    ) throws -> Membership? {
        let fields = """
        pullRequest(number:\(target.id.number)) {
          \(Self.fields)
          stack { id entries(first:100,after:$after) {
            \(Self.pagination) nodes { position pullRequest { \(Self.fields) } }
          } }
        }
        """
        var identity: String?
        let entries: [Stack.Entry] = try collect { cursor in
            let result = try request(
                name: enabled.source.name,
                expected: enabled,
                fields: fields,
                paged: true,
                after: cursor,
            )
            guard let pull = result.repository.pullRequest,
                  try pull.summary(in: enabled.source) == target else { throw Access.stale }
            guard let stack = pull.stack else {
                guard cursor == nil else { throw Access.stale }
                return Page(
                    totalCount: 0,
                    nodes: [],
                    pageInfo: .init(hasNextPage: false, endCursor: nil),
                )
            }
            guard !stack.id.isEmpty,
                  identity == nil || identity == stack.id else { throw Access.stale }
            identity = stack.id
            return stack.entries
        }
        guard let identity else { return nil }
        let ordered = entries.sorted { $0.position < $1.position }
        var members: [PullSummary] = []
        for (offset, entry) in ordered.enumerated() {
            let member = try entry.pullRequest.summary(in: enabled.source)
            guard entry.position == offset + 1 else { throw Access.stale }
            if let parent = members.last, member.baseRef != parent.headRef {
                // After a parent's merge, GitHub can keep it in the stack
                // and retarget its child to the branch the parent merged into.
                guard parent.state == "MERGED", member.baseRef == parent.baseRef
                else { throw Access.stale }
            }
            members.append(member)
        }
        guard members.contains(target), Set(members.map(\.id)).count == members.count
        else { throw Access.stale }
        return Membership(stackID: identity, members: members)
    }

    private func read(_ enabled: EnabledRepository, number: Int) throws -> Pull {
        guard number > 0 else { throw Access.invalid }
        let fields = "pullRequest(number:\(number)) { \(Self.fields) }"
        let result = try request(name: enabled.source.name, expected: enabled, fields: fields)
        guard let pull = result.repository.pullRequest, pull.number == number
        else { throw Access.missing }
        return pull
    }

    func verifyAccess(_ enabled: EnabledRepository, number: Int) throws {
        let fields = "pullRequest(number:\(number)) { \(Self.fields) }"
        let result = try request(name: enabled.source.name, expected: enabled, fields: fields)
        guard let pull = result.repository.pullRequest, pull.number == number,
              pull.repository.id == enabled.source.id else { throw Access.missing }
    }

    func metadata(_ enabled: EnabledRepository, number: Int) throws -> PullMetadata {
        let pull = try read(enabled, number: number)
        let summary = try pull.summary(in: enabled.source)
        let members: [PullSummary]
        let issue: String?
        do {
            let first = try membership(enabled, target: summary)
            if let first {
                guard try membership(enabled, target: summary) == first else { throw Access.stale }
            }
            members = first?.members ?? []
            issue = nil
        } catch is AccountChanged {
            throw AccountChanged()
        } catch Access.denied {
            throw Access.denied
        } catch {
            // A partial stack must never claim an ordering. The selected PR can
            // still stand on its own if its account and comparison remain valid.
            try Task.checkCancellation()
            members = []
            issue = "Could not verify every stack member. Showing this pull request on its own."
        }
        let verified = try read(enabled, number: number)
        guard try verified.summary(in: enabled.source) == summary, verified.body == pull.body
        else { throw Access.stale }
        return PullMetadata(summary: summary, body: pull.body, stack: members, issue: issue)
    }
}
