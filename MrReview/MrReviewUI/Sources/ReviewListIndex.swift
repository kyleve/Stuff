import Foundation
import MrReviewAPI

struct ReviewSubject {
    let title: String
    let kind: String
    let scope: String?

    private static let kinds = [
        "feat": "Feature",
        "fix": "Fix",
        "perf": "Perf",
        "test": "Test",
        "docs": "Docs",
        "ci": "CI",
        "chore": "Chore",
        "refactor": "Refactor",
        "build": "Build",
        "style": "Style",
        "design": "Design",
        "revert": "Revert",
        "convention": "Convention",
        "localization": "Localization",
    ]

    init(_ original: String) {
        guard let match = original.wholeMatch(
            of: /^([a-z]+)(?:\(([^()\r\n]+)\))?(!?):[ \t]+(\S.*)$/,
        ), let name = Self.kinds[String(match.1)] else {
            title = original
            kind = "PR"
            scope = nil
            return
        }
        title = String(match.4)
        kind = name + String(match.3)
        scope = match.2.map(String.init)
    }
}

extension PullChangeCounts {
    /// Prefer source changes even if tests or generated history dwarf them.
    /// Treat history as the primary change only when nothing else changed.
    var primary: PullChangeCount {
        if let code = categories.first(where: { $0.category == "App code" && $0.files > 0 }) {
            return code
        }
        return categories.filter { $0.category != "Plan revision history" }.max {
            (UInt(clamping: $0.additions) + UInt(clamping: $0.deletions), $0.files)
                < (UInt(clamping: $1.additions) + UInt(clamping: $1.deletions), $1.files)
        } ?? categories.first ?? total
    }
}

enum LibraryIdentity: Hashable {
    case pull(PullID, UUID)
    case plan(String)

    init(_ target: InboxTarget) {
        switch target {
            case let .plan(id), let .batch(id), let .draft(id, _, _, _): self = .plan(id)
            case let .passage(page): self = .plan(page.reviewID)
            case let .pull(id, registration): self = .pull(id, registration)
            case let .code(code): self = .pull(code.id, code.registration)
            case let .bookmark(bookmark):
                switch bookmark.location {
                    case let .plan(page): self = .plan(page.reviewID)
                    case let .pull(pin): self = .pull(pin.id, pin.registration)
                }
        }
    }

    var target: InboxTarget {
        switch self {
            case let .pull(id, registration): .pull(id, registration: registration)
            case let .plan(id): .plan(id)
        }
    }
}

struct ReviewListInfo: Identifiable {
    let id: LibraryIdentity
    let original: String
    let subject: ReviewSubject?
    let source: String
    let draft: Bool
    let changes: PullChangeCounts?
    let stack: [PullSummary]
    let focus: [String]
    let focusCount: Int
    let planStatus: String?

    init(_ summary: PullSummary, listing: PullListing, members: [Int: PullSummary]) {
        let data = listing.details?[summary.id.number]
        id = .pull(summary.id, listing.repository.registration)
        original = summary.title
        subject = ReviewSubject(original)
        source = "\(summary.id.repository) #\(summary.id.number)"
        draft = summary.draft
        changes = data?.changes
        let numbers = data?.stack ?? []
        let complete = numbers.compactMap { members[$0] }
        stack = numbers.count > 1 && complete.count == numbers.count &&
            numbers.contains(summary.id.number) && Set(numbers).count == numbers
            .count ? complete : []
        focus = data?.focus ?? []
        focusCount = data?.focusCount ?? focus.count
        planStatus = nil
    }

    init(_ plan: ReviewSummary) {
        id = .plan(plan.id)
        original = plan.title
        subject = nil
        source = plan.series
        draft = false
        changes = nil
        stack = []
        focus = plan.details?.focus ?? []
        focusCount = plan.details?.focusCount ?? 0
        planStatus = plan.details.map { details in
            var fields = [details.pages == 1 ? "1 page" : "\(details.pages) pages"]
            if let count = details.revisions, count > 0 {
                fields.append(count == 1 ? "1 revision" : "\(count) revisions")
            }
            if let count = details.openThreads, count > 0 {
                fields.append(count == 1 ? "1 open thread" : "\(count) open threads")
            }
            return fields.joined(separator: " · ")
        }
    }

    var stackLabel: String? {
        guard case let .pull(id, _) = id,
              let slot = stack.firstIndex(where: { $0.id == id }) else { return nil }
        return "Stack \(slot + 1) of \(stack.count)"
    }

    var focusLabel: String? {
        guard focusCount > 0 else { return nil }
        return focusCount == 1 ? "1 focus area" : "\(focusCount) focus areas"
    }

    func matches(_ query: String) -> Bool {
        query.isEmpty || [
            original,
            source,
            subject?.kind,
            stackLabel,
            focusLabel,
            changes?.primary.category,
            draft ? "Draft" : nil,
        ]
        .compactMap(\.self).joined(separator: " ").localizedCaseInsensitiveContains(query)
        || focus.contains { $0.localizedCaseInsensitiveContains(query) }
    }
}

/// Join by registration as well as number. Re-enabling a repository must
/// never lend the new listing's details to an old saved location.
struct ReviewListIndex {
    private var entries: [LibraryIdentity: ReviewListInfo] = [:]

    init(listings: [PullListing], plans: [ReviewSummary]) {
        for listing in listings where !listing.denied {
            var members: [Int: PullSummary] = [:]
            for pull in listing.pulls where pull.id.repository == listing.repository.name {
                members[pull.id.number] = pull
            }
            for summary in members.values {
                let info = ReviewListInfo(summary, listing: listing, members: members)
                entries[info.id] = info
            }
        }
        for plan in plans where !plan.paused {
            entries[.plan(plan.id)] = ReviewListInfo(plan)
        }
    }

    subscript(_ key: LibraryIdentity) -> ReviewListInfo? {
        entries[key]
    }
}

struct ReviewPreview: Identifiable, Hashable {
    enum Page: String {
        case changes = "Changes"
        case focus = "Review focus"
        case stack = "Stack"
    }

    let identity: LibraryIdentity
    let page: Page
    var id: Self {
        self
    }
}
