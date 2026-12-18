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
    private let offlineNotice: Bool

    init(
        connection: ReviewSession.Connection,
        showingSaved: Bool,
        page: InboxPage?,
        problems: [String],
        offlineNotice: Bool = false,
    ) {
        self.offlineNotice = offlineNotice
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
                if !offlineNotice || !connection.isOffline {
                    messages.insert(explanation(error), at: 0)
                }
                if case .differentBuild = error as? ReviewClientError {
                    phase = .updateRequired
                } else {
                    phase = .interrupted
                }
            case .checking, .unpaired:
                phase = page == nil ? .loading : .refreshing
            case .current:
                if offlineNotice || showingSaved || (!problems.isEmpty && page == nil) {
                    phase = .incomplete
                } else if page == nil {
                    phase = .loading
                } else if page?.refreshing ?? legacyCheck {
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

    var needsAttention: Bool {
        if offlineNotice, issues.isEmpty {
            return false
        }
        return switch phase {
            case .incomplete, .interrupted, .updateRequired: true
            case .loading, .refreshing, .checked: !issues.isEmpty
        }
    }

    var title: Text {
        switch phase {
            case .loading: Text("Loading reviews…")
            case .refreshing: Text("Refreshing reviews…")
            case .checked:
                if let checked {
                    Text("Checked \(checked, style: .time)")
                } else {
                    Text("Checked")
                }
            case .incomplete: Text("Refresh incomplete")
            case .interrupted: Text(checked == nil ? "Sync interrupted" : "Showing saved reviews")
            case .updateRequired: Text("Versions differ")
        }
    }
}

/// Keep the list's visible area fixed while the mini checks discussions.
/// A warning opens the details directly. The menu keeps them available after
/// the warning clears, alongside the manual scan shortcut.
struct InboxRefresh: View {
    let status: InboxStatus
    let refresh: @MainActor () async -> Void
    @State private var details = false
    @State private var requested = false

    var body: some View {
        Menu {
            Button("Refresh", systemSymbol: .arrowClockwise, action: requestRefresh)
                .keyboardShortcut("r")
            Button("Review Sync…", systemSymbol: .infoCircle) { details = true }
        } label: {
            InboxRefreshLabel(status: status, requested: requested)
        } primaryAction: {
            if status.needsAttention {
                details = true
            } else {
                requestRefresh()
            }
        }
        .menuIndicator(.hidden)
        .sheet(isPresented: $details) {
            InboxSyncDetails(status: status, retry: requestRefresh)
        }
    }

    private func requestRefresh() {
        guard !requested else { return }
        requested = true
        Task {
            await refresh()
            requested = false
        }
    }
}

private struct InboxRefreshLabel: View {
    let status: InboxStatus
    let requested: Bool

    var body: some View {
        if status.needsAttention {
            Label {
                if status.issues.isEmpty {
                    status.title
                } else {
                    let count = status.issues.count
                    Text("\(status.title), \(count) \(count == 1 ? "issue" : "issues")")
                }
            } icon: {
                Image(systemSymbol: .exclamationmarkTriangle)
            }
        } else if requested || status.phase == .loading || status.phase == .refreshing {
            InboxActivityLabel(loading: status.phase == .loading)
        } else {
            Label("Refresh", systemSymbol: .arrowClockwise)
        }
    }
}

private struct InboxActivityLabel: View {
    let loading: Bool
    @State private var visible = false

    /// Brief checks leave the toolbar alone. Removing this label when the
    /// work finishes also cancels the delay and resets the next check.
    private static let indicatorDelay = Duration.milliseconds(500)

    var body: some View {
        let title = loading ? "Loading reviews…" : "Refreshing reviews…"
        Label(
            visible ? title : "Refresh",
            systemSymbol: visible ? .arrowTrianglehead2Clockwise : .arrowClockwise,
        )
        .task {
            do { try await Task.sleep(for: Self.indicatorDelay) }
            catch { return }
            guard !Task.isCancelled else { return }
            visible = true
        }
    }
}

#if DEBUG
    #Preview("Refreshing") { InboxExample(refreshing: true) }
    #Preview("Saved inbox") { InboxExample(interrupted: true) }
#endif
