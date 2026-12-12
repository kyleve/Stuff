import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

/// Pending discussions also include failed and stale checks. Only an active
/// sweep should keep the refresh indicator visible.
struct InboxStatus {
    enum Phase: Equatable {
        case loading
        case refreshing
        case checked
        case incomplete
        case interrupted
        case updateRequired
    }

    let phase: Phase
    let checked: Date?
    let issues: [String]

    init(
        connection: ReviewSession.Connection,
        showingSaved: Bool,
        page: InboxPage?,
        problems: [String],
    ) {
        checked = page?.refreshed
        var messages = problems
        var legacyCheck = false
        if let page {
            // Earlier 0013 services and cached pages listed ordinary probes
            // as warnings. Recognize only the exact message for a pending PR.
            let probes: Set<String> = page.refreshing == nil ? Set(page.pendingDiscussions.map {
                "\($0.repository) #\($0.number) · Checking discussion."
            }) : []
            for issue in page.issues {
                if probes.contains(issue) {
                    legacyCheck = true
                } else {
                    messages.append(issue)
                }
            }
        }
        switch connection {
            case let .interrupted(error):
                messages.insert(explanation(error), at: 0)
                if case .differentBuild = error as? ReviewClientError {
                    phase = .updateRequired
                } else {
                    phase = .interrupted
                }
            case .checking, .unpaired:
                phase = page == nil ? .loading : .refreshing
            case .current:
                if !problems.isEmpty, showingSaved || page == nil {
                    phase = .incomplete
                } else if page == nil {
                    phase = .loading
                } else if showingSaved || (page?.refreshing ?? legacyCheck) {
                    phase = .refreshing
                } else if !messages.isEmpty || page?.pendingDiscussions.isEmpty == false ||
                    page?.baselinePending == true
                {
                    phase = .incomplete
                } else {
                    phase = .checked
                }
        }
        var seen = Set<String>()
        issues = messages.filter { seen.insert($0).inserted }
    }
}

struct InboxFooter: View {
    let status: InboxStatus
    let retry: () -> Void
    @State private var details = false

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            Button {
                details = true
            } label: {
                HStack {
                    InboxSyncLabel(status: status)
                    Spacer()
                    if !status.issues.isEmpty {
                        Text(
                            "\(status.issues.count) \(status.issues.count == 1 ? "issue" : "issues")",
                        )
                    }
                    Image(systemSymbol: .chevronRight).accessibilityHidden(true)
                }
                .font(ReviewFont.footnote)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Show refresh details and actions.")
        }
        .background(.bar)
        .sheet(isPresented: $details) {
            InboxSyncDetails(status: status, retry: retry)
        }
    }
}

struct InboxSyncLabel: View {
    let status: InboxStatus

    var body: some View {
        switch status.phase {
            case .loading: Label("Loading reviews…", systemSymbol: .arrowClockwise)
            case .refreshing: Label("Refreshing reviews…", systemSymbol: .arrowClockwise)
            case .checked:
                if let date = status.checked {
                    Label {
                        Text("Checked \(date, style: .time)")
                    } icon: {
                        Image(systemSymbol: .checkmark)
                    }
                }
            case .incomplete: Label("Refresh incomplete", systemSymbol: .exclamationmarkTriangle)
            case .interrupted:
                Label(
                    status.checked == nil ? "Sync interrupted" : "Showing saved reviews",
                    systemSymbol: .exclamationmarkTriangle,
                )
            case .updateRequired: Label("Versions differ", systemSymbol: .exclamationmarkTriangle)
        }
    }
}

#if DEBUG
    #Preview("Refreshing") { InboxExample() }
    #Preview("Saved inbox") { InboxExample(interrupted: true) }
#endif
