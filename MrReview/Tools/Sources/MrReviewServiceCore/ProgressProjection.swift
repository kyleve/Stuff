import Foundation
import MrReviewAPI

struct ProgressView {
    /// Reading a historical pin can display the current decisions for unchanged
    /// inputs. Only a verified current inventory can introduce withdrawals.
    let displayed: ProgressInventory
    let latest: ProgressInventory?
    let current: Bool

    func rows(_ review: FileReview, missing: Set<String>) -> [(String, ProgressFile)] {
        var items = displayed.files.map { ($0, false) }
        if current {
            items += review.entries.values.filter(\.withdrawn).map(\.item)
                .sorted { ($0.path, $0.key) < ($1.path, $1.key) }.map { ($0, true) }
        }
        return items.map { item, withdrawn in
            let entry = review.entries[item.key]
            let decision = entry?.decision ?? .init()
            let mark = decision.mark
            let lost = decision.lostEvidence || mark?.evidence
                .contains { missing.contains($0.hash) } == true
            let same = entry?
                .fingerprint == (withdrawn ? "withdrawn-" + item.fingerprint : item.fingerprint)
            let editable = current || (latest != nil && same)
            let completed = same && entry?.unchanged == true && !lost && item.issue == nil
            let missingPage = withdrawn && item.page?.contains { missing.contains($0.hash) } == true
            let issue = missingPage ?
                "The last page or one of its figures is missing. Restore the saved inputs before acknowledging this withdrawal." :
                item.issue
            let state: ProgressState = if withdrawn {
                decision.acknowledged && issue == nil ? .acknowledged : .remaining
            } else if completed {
                mark?.state ?? .remaining
            } else {
                .remaining
            }
            let changed = withdrawn || decision.interrupted || (mark != nil && !completed)
            let reason: String? = if withdrawn {
                "Withdrawn from this review. Inspect the last available version."
            } else if lost {
                "The saved review inputs are missing or damaged. Inspect the full file and mark it again."
            } else if decision
                .interrupted
            {
                "Changed during unfinished reading or returned after withdrawal. Start with the full file."
            } else if changed {
                mark?.state == .skipped ? "Changed since skip." : "Changed since review."
            } else if !editable {
                "Earlier version. Open the current review to make a decision."
            } else {
                nil
            }
            let compare = withdrawn ? issue == nil :
                (!lost && mark?.state == .reviewed && !completed)
            let target = ProgressTarget(
                review: displayed.review,
                fileID: withdrawn ? "withdrawn-" + item.key : item.id,
                fingerprint: withdrawn ? "withdrawn-" + item
                    .fingerprint : item.fingerprint,
                generation: entry?.generation ?? UUID(),
            )
            return (
                item.key,
                ProgressFile(
                    path: item.path,
                    target: target,
                    state: state,
                    editable: editable,
                    withdrawn: withdrawn,
                    changed: changed,
                    reason: reason,
                    issue: issue,
                    canCompare: compare,
                    preferComparison: compare && !withdrawn && !decision
                        .interrupted,
                ),
            )
        }
    }
}

extension Library {
    func remaining(source: PullRepository, summary: PullSummary) -> Int? {
        guard !denied(source), let review = state.progress?.reviews[.pull(
                  source.registration,
                  summary.id.number,
              )],
              review.inventory?.summary == summary else { return nil }
        return review.remaining
    }

    func remaining(reviewID: String, digest: String) -> Int? {
        guard let review = state.progress?.reviews[.plan(reviewID)],
              review.inventory?.planDigest == digest else { return nil }
        return review.remaining
    }

    func homeBookmarks(grant: DeviceGrant) -> [ProgressBookmark] {
        guard state.grants.contains(grant), !isStopped else { return [] }
        return (state.progress?.reviews.values.map { bookmarks($0, grant: grant) } ?? [])
            .flatMap(\.self).sorted { $0.saved > $1.saved }
    }

    func bookmarks(_ review: FileReview, grant: DeviceGrant) -> [ProgressBookmark] {
        review.bookmarks.compactMap { device, value in
            guard let owner = state.grants.first(where: { $0.id == device }) else { return nil }
            switch value.location {
                case let .pull(pin):
                    guard let source = try? enabled(pin.id.repository).source,
                          source.registration == pin.registration,
                          !denied(source) else { return nil }
                case let .plan(page):
                    guard let series = state.registrations
                        .first(where: { $0.value.id == page.reviewID })?.key,
                        let registration = state.registrations[series],
                        let (source, name) = try? plan(series),
                        (try? source.documents.seriesIdentity(series: name)) == registration
                            .identity,
                          (try? source.documents.isPaused(series: name)) == false
                    else { return nil }
                    if let association = page.association {
                        guard let source = try? enabled(association.id.repository).source,
                              !denied(source), source.registration == association.registration,
                              state.pulls?.bindingIDs[series] == association.binding,
                              state.pulls?.bindings[source.id]?[series] == registration
                        else { return nil }
                    }
            }
            let entry = review.entries[value.key]
            let restored = entry?.fingerprint == value.target.fingerprint && entry?
                .withdrawn == false ? entry?.id : nil
            return ProgressBookmark(
                deviceID: device,
                deviceName: owner.deviceName,
                currentDevice: device == grant.id,
                location: value.location,
                target: value.target,
                sequence: value.sequence,
                saved: value.saved,
                restoredFileID: restored,
            )
        }.sorted { $0.saved > $1.saved }
    }
}
