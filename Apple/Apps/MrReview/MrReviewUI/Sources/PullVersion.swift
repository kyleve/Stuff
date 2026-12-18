import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

@MainActor
struct PullConnections {
    var rules: PullRuleService?
    var discussion: CodeService?
    var viewers: PullViewerService?
    var documents: PullDocumentService?

    static func live(_ session: ReviewSession, _ review: PullReview) -> Self {
        .init(
            rules: .live(session, review: review),
            discussion: .live(session, review),
            viewers: .live(session, review: review),
            documents: .live(session, review: review),
        )
    }
}

struct PullVersionOffer {
    let latest: PullReview
    let changes: PullVersionChanges
}

enum PullVersionAction {
    case updated
    case offer(PullVersionOffer)
    case replace
}

extension PullReader {
    var holdsComparison: Bool {
        code?.holdsComparison == true || !saving.isEmpty || previewing || explaining != nil ||
            viewers?.presented != nil || viewers?.saving == true ||
            viewers?.openSource?.fileID != nil || viewers?
            .composeAfterDismiss != nil || awaitingLink
    }

    var readyMetadata: String? {
        guard let pendingMetadata, !holdsComparison else { return nil }
        return pendingMetadata.diff.id
    }

    func applyPendingMetadata() {
        if let pendingMetadata, update(pendingMetadata) {
            self.pendingMetadata = nil
        }
    }

    /// A listing can lag the detail response. Only a complete, authorized
    /// comparison can change the review or present a version to the reader.
    func receive(_ next: PullReview, opening: Bool, linked: Bool) throws -> PullVersionAction {
        guard next.repository == review.repository,
              next.metadata.summary.id == review.metadata.summary.id
        else { throw InboxRouteError.missing }

        pendingMetadata = nil
        if next.diff.id != review.diff.id, sameFiles(as: next) {
            // Exact links keep their original description. In a live review
            // let an editor or viewer finish before retiring its services.
            if linked, !opening {
                return .updated
            }
            if holdsComparison {
                pendingMetadata = next
                return .updated
            }
        }
        if update(next) {
            return .updated
        }
        if opening {
            // An edit can start after the user chooses Open latest.
            guard let code, code.hasPendingEdits else { return .replace }
            code.resumePendingEdit()
            code.operationIssue = "Save or cancel your comment before switching versions."
        }

        return .offer(.init(
            latest: next,
            changes: PullVersionChanges(from: review.diff, to: next.diff),
        ))
    }
}

struct PullVersionToolbar: ToolbarContent {
    let reader: PullReader
    let offer: PullVersionOffer?
    let loading: Bool
    let open: () -> Void

    var body: some ToolbarContent {
        if let offer {
            ToolbarItem(placement: .principal) {
                PullVersionButton(
                    reader: reader,
                    latest: offer.latest,
                    changes: offer.changes,
                    loading: loading,
                    open: open,
                )
                .id(offer.latest.diff.id)
            }
        } else {
            ToolbarItem {
                Button("Open latest", systemSymbol: .arrowClockwise, action: open)
                    .disabled(loading)
            }
        }
    }
}
