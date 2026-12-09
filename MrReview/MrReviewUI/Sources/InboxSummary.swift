import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct InboxStatus {
    let retry: Bool
    let current: Bool

    init(connection: ReviewSession.Connection, showingSaved: Bool, problem: Bool) {
        switch connection {
            case .interrupted:
                retry = true
                current = false
            case .current:
                retry = problem
                current = !showingSaved && !problem
            case .checking, .unpaired:
                retry = problem
                current = false
        }
    }
}

struct InboxSummary: View {
    let status: InboxStatus
    let problem: String?
    let page: InboxPage?
    let rows: [InboxRow]
    let query: String
    let retry: () -> Void
    let all: () -> Void

    var body: some View {
        if status.retry || page != nil {
            InboxRefresh(status: status, page: page, problem: problem, retry: retry)
        }
        if let page {
            if !page.pendingDiscussions.isEmpty {
                Text("Discussion checks pending · \(page.pendingDiscussions.count)")
                    .font(.caption)
            }
            if page.baselinePending {
                Text("Checking the initial notification history.")
            }
            ForEach(page.issues, id: \.self) { issue in Label(
                issue,
                systemSymbol: .exclamationmarkTriangle,
            ) }
            if rows.allSatisfy({ $0.section == .activity }) {
                if page.emptySelection, status.current {
                    Text(
                        "Choose a review on the Mac mini. Register a plan checkout or enable a GitHub repository, then refresh here.",
                    )
                    Button("All reviews", action: all)
                } else if page.issues.isEmpty, page.pendingDiscussions.isEmpty,
                          status.current
                {
                    Text("Nothing due. You can still open any review in All reviews.")
                } else if status.current {
                    Text("Some sources are unavailable. More work may appear after refresh.")
                }
            } else if !query.isEmpty,
                      !InboxSection.allCases.contains(where: { !InboxGroup.groups(
                          rows,
                          section: $0,
                          query: query,
                      ).isEmpty })
            {
                Text("No matching inbox items.")
            }
        } else if !status.retry {
            ProgressView("Checking the inbox")
        }
    }
}

private struct InboxRefresh: View {
    let status: InboxStatus
    let page: InboxPage?
    let problem: String?
    let retry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if status.retry {
                Text(problem
                    .map { "Inbox refresh incomplete. " + $0 } ?? "Inbox refresh interrupted.")
            }
            if let date = page?.refreshed {
                let label = status.current ? "Inbox checked" : "Showing saved inbox · Last checked"
                Text("\(label) \(date, style: .date) · \(date, style: .time)")
                    .font(.caption)
            }
            if status.retry {
                Button("Retry", action: retry)
            }
        }
    }
}

#if DEBUG
    #Preview("Saved inbox") { InboxExample(interrupted: true) }
#endif
