import Foundation
import MrReviewAPI
import MrReviewDocuments

/// A scan takes no mutable service state across the suspension. When it returns,
/// the library merges only checkout-derived data into its latest checkpoint.
struct PlanScan: Sendable {
    let primary: PlanCheckout
    let selections: [RegisteredWorktree]
    let sources: [UUID: PlanCheckout]
    let registrations: [String: Registration]

    func read() throws -> PlanIndex {
        try PlanIndex(scan: self)
    }
}

struct IndexedDiscussion: Sendable {
    let discussion: ReviewDiscussion
    let differs: Bool
}

struct PlanIndex: Sendable {
    var inventory = [ReviewSummary]()
    var registrations = [String: Registration]()
    var unavailable = [UUID: String]()
    var issues = [String]()
    var discussions = [String: IndexedDiscussion]()

    init(scan input: PlanScan) throws {
        inventory = try scan(input.primary, existingRegistrations: input.registrations)
        for selection in input.selections {
            do {
                guard let source = input.sources[selection.id] else { throw Access.missing }
                var partial = PlanIndex()
                let reviews = try partial.scan(source, existingRegistrations: input.registrations)
                inventory += reviews
                registrations.merge(partial.registrations) { old, _ in old }
                discussions.merge(partial.discussions) { old, _ in old }
                issues += partial.issues
            } catch {
                // Keep the old IDs private. Restoring the exact checkout can
                // recover links and drafts without disclosing a stale title.
                let retained = input.registrations
                    .filter { $0.key.hasPrefix(selection.id.uuidString + "/") }
                registrations.merge(retained) { old, _ in old }
                unavailable[selection.id] = "\(selection.label) is unavailable. Check the registered worktree and branch on the mini."
            }
        }
    }

    init() {}

    /// Inventory cursors cover plan content and discussion changes. A git
    /// commit can also change the local-work row without touching either.
    func homeChanged(from previous: Self) -> Bool {
        unavailable != previous.unavailable || issues != previous.issues ||
            discussions.mapValues(\.differs) != previous.discussions.mapValues(\.differs)
    }

    private mutating func scan(
        _ source: PlanCheckout,
        existingRegistrations: [String: Registration],
    ) throws -> [ReviewSummary] {
        let documents = source.documents
        let installation = source.installation
        var existing = [String: Registration]()
        for (key, registration) in existingRegistrations {
            guard let name = key.split(separator: "/").last else { continue }
            let series = String(name)
            if source.key(series) == key {
                existing[series] = registration
            }
        }
        var inventory: [ReviewSummary] = []
        let changes: InboxPlanChanges?
        do { changes = try InboxPlanChanges(checkout: installation.checkout) }
        catch {
            changes = nil
            issues
                .append(
                    "\(source.label) · Could not compare local plan changes with the checkout commit.",
                )
        }
        var prepared = [String: IndexedDiscussion]()
        let listings = try documents.scan { series, inputs in
            prepared[series] = IndexedDiscussion(
                discussion: inputs.discussion,
                differs: changes?.differs(inputs, series: series) == true,
            )
        }
        // A repair can temporarily remove even README.md. Keep the exact old
        // registration in the inventory so clients retain pending drafts. The
        // pause outlives both the service and its disposable private store.
        for series in Set(listings.keys).union(existing.keys).sorted() {
            if try documents.isPaused(series: series) {
                guard let retained = existing[series] ?? listings[series].map({
                    Registration(identity: $0.identity, id: UUID().uuidString)
                }) else { continue }
                registrations[source.key(series)] = retained
                inventory.append(ReviewSummary(
                    id: retained.id,
                    title: source.title(series),
                    worktree: source.selection?.id,
                    series: series,
                    digest: "",
                    issue: PlanLibrary.pausedMessage,
                    seriesIdentity: retained.identity,
                    paused: true,
                ))
                continue
            }
            guard let listing = listings[series] else { continue }
            let registration: Registration = if let old = existing[series],
                                                old.identity == listing.identity
            {
                old
            } else {
                Registration(identity: listing.identity, id: UUID().uuidString)
            }
            registrations[source.key(series)] = registration
            let history: ValidatedHistory?
            do {
                history = try documents.reviewHistory(series: series)
            } catch {
                // If even the directory is unreadable keep the draft available.
                history = nil
            }
            let discussion: ReviewDiscussion?
            if let indexed = prepared[series] {
                discussions[registration.id] = indexed
                discussion = indexed.discussion
            } else {
                do { discussion = try documents.discussionSummary(series: series) }
                catch {
                    // A damaged conversation cannot certify that all work is done.
                    // Preserve access to the readable plan and surface uncertainty.
                    discussion = nil
                }
            }
            guard try documents.seriesIdentity(series: series) == listing.identity
            else { throw Access.stale }
            inventory.append(ReviewSummary(
                id: registration.id,
                title: source.title(listing.content?.pages.first?.title ?? series),
                worktree: source.selection?.id,
                series: series,
                digest: listing.content?.digest ?? "",
                issue: listing.content == nil ? "Plan unavailable" : listing.content?.issues.first,
                historyDigest: history?.digest,
                historyIssue: history == nil ?
                    "History unavailable. Run mr-review check on this series." : history?.issue,
                discussionDigest: discussion?.digest,
                guidanceDigest: discussion?.guidanceDigest,
                discussionIssue: discussion == nil ?
                    "Discussion unavailable. Inspect this series before continuing." : discussion?
                    .issues.first,
                seriesIdentity: listing.identity,
                clearanceDigest: ClearanceReports.digest(
                    home: installation.home,
                    series: series,
                    registration: listing.identity,
                ),
                details: listing.content.map { content in
                    PlanListDetails(
                        pages: content.pages.count,
                        revisions: history?.issue == nil ? history?.revisions.count : nil,
                        openThreads: discussion.flatMap { value in
                            value.issues.isEmpty ? value.threads.count { !$0.resolved } : nil
                        },
                        focusCount: content.focus.count,
                        focus: content.focus.prefix(8).map { note in
                            // Limit the cost of a preview in each 64-plan sync page.
                            ReviewSummary.inventoryPreview(note.reason, maxBytes: 160)
                        },
                    )
                },
            ).inventoryEntry)
        }
        return inventory
    }
}

/// Blocking Git, file validation and parsing run here, never on the HTTP
/// event loops or the actor that handles revocation and interactive reads.
actor PlanScanner {
    private nonisolated let queue = DispatchSerialQueue(label: "com.stuff.mrreview.plans")
    nonisolated var unownedExecutor: UnownedSerialExecutor {
        queue.asUnownedSerialExecutor()
    }

    func read(_ input: PlanScan, diagnostics: Diagnostics) throws -> PlanIndex {
        let started = ContinuousClock.now
        let index = try input.read()
        diagnostics.record(.indexed, started.duration(to: .now))
        return index
    }
}
