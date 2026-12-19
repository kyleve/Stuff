import Foundation
import MrReviewAPI

enum DiscussionItem: Hashable, Identifiable {
    case thread(String)
    case note(String)

    var id: Self {
        self
    }

    init?(link: ReviewDestination) {
        if let id = link.thread {
            self = .thread(id)
        } else if let id = link.note {
            self = .note(id)
        } else {
            return nil
        }
    }

    func link(from page: ReviewDestination) -> URL {
        var thread: String?
        var note: String?
        switch self {
            case let .thread(id): thread = id
            case let .note(id): note = id
        }
        return ReviewDestination(
            reviewID: page.reviewID,
            pageID: page.pageID,
            section: page.section,
            digest: page.digest,
            revision: page.revision,
            from: page.from,
            thread: thread,
            note: note,
            association: page.association,
        ).url
    }
}

struct DiscussionMark: Identifiable, Hashable {
    let id: DiscussionItem
    let label: String
    let anchor: DiscussionAnchor

    var selection: ProseSelection? {
        guard let quote = anchor.quote, !anchor.spans.isEmpty else { return nil }
        return ProseSelection(quote: quote, spans: anchor.spans)
    }
}

/// A placement belongs to exactly one displayed snapshot. A row ID can be
/// reused after a draft changes or on the other side of a comparison.
struct DiscussionIndex {
    private struct Location: Hashable {
        let page: String
        let block: String
    }

    private var marks: [Location: [DiscussionMark]] = [:]
    private var pages: [String: Set<DiscussionItem>] = [:]
    private var placements: [DiscussionItem: DiscussionAnchor] = [:]

    init() {}

    init(_ discussion: ReviewDiscussion, digest: String) {
        for thread in discussion.threads {
            guard let anchor = thread.placement, anchor.digest == digest else { continue }
            add(DiscussionMark(id: .thread(thread.id), label: thread.label, anchor: anchor))
        }
        for note in discussion.guidance {
            guard let anchor = note.placement, anchor.digest == digest else { continue }
            add(DiscussionMark(id: .note(note.id), label: note.label, anchor: anchor))
        }
    }

    private mutating func add(_ mark: DiscussionMark) {
        let location = Location(page: mark.anchor.page, block: mark.anchor.blockID)
        marks[location, default: []].append(mark)
        pages[location.page, default: []].insert(mark.id)
        placements[mark.id] = mark.anchor
    }

    subscript(item: DiscussionItem) -> DiscussionAnchor? {
        placements[item]
    }

    func marks(page: String, block: String) -> [DiscussionMark] {
        marks[Location(page: page, block: block)] ?? []
    }

    func items(page: String, blocks: [String]? = nil) -> Set<DiscussionItem> {
        guard let blocks else { return pages[page] ?? [] }
        return Set(blocks.flatMap { marks(page: page, block: $0).map(\.id) })
    }

    static func countLabel(_ items: Set<DiscussionItem>) -> String {
        let threads = items.filter {
            if case .thread = $0 {
                true
            } else {
                false
            }
        }.count
        let notes = items.count - threads
        var labels: [String] = []
        if threads > 0 {
            labels.append(threads == 1 ? "1 thread" : "\(threads) threads")
        }
        if notes > 0 {
            labels.append(notes == 1 ? "1 note" : "\(notes) notes")
        }
        return labels.joined(separator: ", ")
    }
}

struct DiscussionTarget {
    let anchor: DiscussionAnchor
    let excerpt: String
    let kind: BlockKind

    init(content: ReviewContent, revision: String?, page: ReviewDocument, block: ReviewBlock) {
        let asset = block.assetID.flatMap { id in content.assets.first { $0.id == id } }
        anchor = DiscussionAnchor(
            page: page.path,
            blockID: block.id,
            digest: content.digest,
            revision: revision,
            assetDigest: asset?.digest,
        )
        excerpt = block.source
        kind = block.kind
    }

    func selecting(_ selection: ProseSelection?) -> DiscussionAnchor {
        DiscussionAnchor(
            page: anchor.page,
            blockID: anchor.blockID,
            digest: anchor.digest,
            revision: anchor.revision,
            quote: selection?.quote,
            spans: selection?.spans ?? [],
            assetDigest: anchor.assetDigest,
        )
    }

    var name: String {
        switch kind {
            case .heading: "section"
            case .paragraph: "paragraph"
            case .code: "code block"
            case .diagram: "diagram"
            case .figure: "figure"
            case .table: "table"
            case .list: "list"
            case .quote: "quotation"
            case .rule: "divider"
            case .raw: "block"
        }
    }
}

extension DiscussionAnchor {
    var version: DiscussionVersion {
        DiscussionVersion(revision: revision, digest: digest)
    }

    var versionLabel: String {
        version.label
    }

    var needsParagraphChoice: Bool {
        quote != nil && spans.isEmpty
    }
}

extension ReviewThread {
    var label: String {
        let first = events.first?.body ?? "Discussion"
        return "\(resolved ? "Resolved" : "Open") · \(first.prefix(72))"
    }
}

extension GuidanceNote {
    /// A lone proposal follows reattachments. When an in-force note also
    /// exists the proposal keeps its own target until the owner adopts it.
    func target(for wording: DiscussionEvent) -> DiscussionContext? {
        guard wording.id == (effective ?? proposal)?.id else { return wording.context }
        return events.last { $0.context?.anchor == anchor }?.context ?? wording.context
    }

    func draft(
        for wording: DiscussionEvent,
        decision: DiscussionDraft.Decision?,
    ) -> DiscussionDraft? {
        guard let guidance = wording.guidance else { return nil }
        let record = DiscussionDraft.Record(id: id, expected: latest)
        let purpose = decision.map { DiscussionDraft.Purpose.decide($0, record) }
            ?? .guidance(editing: record, promotedFrom: nil)
        let target = target(for: wording)
        return DiscussionDraft(
            purpose: purpose,
            anchor: target?.anchor,
            excerpt: target?.excerpt ?? "",
            paragraphAccepted: true,
            body: wording.body,
            kind: guidance.kind,
            scope: guidance.scope,
            source: guidance.source ?? "",
        )
    }

    var latestWording: DiscussionEvent? {
        events.last { $0.guidance != nil }
    }

    var label: String {
        "Guidance · \((proposal ?? effective ?? latestWording)?.body.prefix(72) ?? "Note")"
    }
}

extension DiscussionActor {
    var label: String {
        switch self {
            case let .agent(name): name == "Agent" ? name : "\(name) · Agent"
            case let .owner(name): name == "Owner" ? name : "\(name) · Owner"
        }
    }
}

extension GuidanceScope {
    var label: String {
        switch self {
            case .series: "Whole plan"
            case let .page(path): path
            case .target: "Selected passage"
        }
    }
}

struct GuidanceWording: Hashable {
    let kind: GuidanceKind
    let scope: GuidanceScope
    let source: String?
    let promotedFrom: String?
    let reason: String?
}

extension DiscussionEvent {
    var viewedLabel: String {
        viewed?.label ?? "Version unknown"
    }

    var isMessage: Bool {
        switch action {
            case .post, .reply: true
            default: false
        }
    }

    var guidance: GuidanceWording? {
        guard case let .guide(_, _, kind, scope, source, promoted, _, _, reason) = action
        else { return nil }
        return GuidanceWording(
            kind: kind,
            scope: scope,
            source: source,
            promotedFrom: promoted,
            reason: reason,
        )
    }

    var body: String {
        action.body
    }
}

extension DiscussionAction {
    var body: String {
        switch self {
            case let .post(_, body, _, _, _, _, _), let .reply(_, _, _, _, body),
                 let .guide(_, body, _, _, _, _, _, _, _), let .evidence(_, _, body, _): body
            case let .adopt(_, _, reason), let .decline(_, _, reason),
                 let .withdraw(_, _, reason, _), let .reconcile(_, _, reason): reason
            case .queueEdit, .resolve, .reopen, .cancel, .startEdit, .transfer, .reattach: ""
        }
    }

    var title: String {
        switch self {
            case let .post(_, _, handler, _, _, _, _): handler == .batch ? "Added to batch" : "Asked now"
            case .reply: "Answered"
            case let .transfer(_, _, _, _, handler): handler == .batch ? "Moved to batch" : "Moved to Ask now"
            case .cancel: "Withdrew request"
            case .startEdit: "Started edits"
            case .reconcile: "Reviewed interrupted edits"
            case .resolve: "Resolved"
            case .reopen: "Reopened"
            case .reattach: "Reattached"
            case .guide: "Recorded guidance"
            case .adopt: "Adopted requirement"
            case .decline: "Declined proposal"
            case let .withdraw(_, _, _, replacement): replacement == nil ? "Withdrew guidance" : "Replaced guidance"
            case .queueEdit: "Included guidance in edit pass"
            case .evidence: "Added evidence"
        }
    }
}
