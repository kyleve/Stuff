import MrReviewAPI
import MrReviewCore
import SwiftUI

struct ClearanceView: View {
    let reader: DiscussionReader
    @Environment(\.scenePhase) private var phase

    var body: some View {
        // A server check can expire without a change to the plan. Re-read
        // its status while this report is visible, including on foreground.
        List {
            ConversationSection(title: "Review checks") {
                Text(
                    "A clear check leaves approval with you. Independent work can continue while other questions are open.",
                )
                Button("Refresh report") { reader.refresh() }
                if case let .failed(_, error) = reader.activity.check {
                    Text(explanation(error))
                }
                if !reader.connected {
                    Text("Offline. Reconnect for a current check.")
                }
                if !reader.outbox.sends.isEmpty {
                    Button(
                        "Sync \(reader.outbox.sends.count) pending sends before relying on the report",
                    ) {
                        reader.browse(.drafts)
                    }
                }
                if !reader.outbox.drafts.isEmpty {
                    Text("Private drafts stay outside these checks until sent.")
                }
            }
            if reader.summary != nil, let report = reader.activity.clearance {
                let current = reader.hasCurrentCheck
                ConversationSection(title: current ? "Checked scope" :
                    "Last known scope · Recheck required")
                {
                    Text(report.scope)
                    Text(report.checkedAt.map { "Last checked · " + $0 } ?? "No recorded check")
                }
                ClearanceSection(
                    title: "Plan sign-off",
                    result: report.signOff,
                    current: current,
                )
                ClearanceSection(
                    title: "Completion",
                    result: report.completion,
                    current: current,
                )
                ConversationSection(title: current ? "Publication" :
                    "Previous publication report")
                {
                    Text(report.publication)
                    ForEach(report.evidence.indices, id: \.self) {
                        ClearanceMessage(text: report.evidence[$0])
                    }
                }
            } else {
                Text(
                    "Unknown. Refresh or run a clearance check on the designated Mac checkout.",
                )
            }
            LocalBlockers(reader: reader)
        }
        .conversationList()
        .task(id: phase) {
            guard phase == .active else { return }
            while !Task.isCancelled {
                await reader.refreshActivity()
                do { try await Task.sleep(for: .seconds(60)) }
                catch { return }
            }
        }
    }
}

private struct LocalBlockers: View {
    let reader: DiscussionReader

    var body: some View {
        if let discussion = reader.discussion {
            let open = discussion.threads.filter { !$0.resolved }
            ConversationSection(title: "Open local discussions (\(open.count))") {
                ForEach(open) { thread in
                    Button(thread.label) { reader.open(.thread(thread.id), reveal: true) }
                }
                if open.isEmpty {
                    Text("No open threads in the loaded discussion.")
                }
            }
        }
    }
}

private struct ClearanceSection: View {
    let title: String
    let result: ClearanceResult
    let current: Bool

    var body: some View {
        ConversationSection(title: title) {
            Text(current ? result.status.capitalized : "Unknown · Recheck required")
                .font(ReviewFont.headline)
            ForEach(result.blockers.indices, id: \.self) {
                ClearanceMessage(text: result.blockers[$0])
            }
            ForEach(result.unknowns.indices, id: \.self) {
                ClearanceMessage(text: result.unknowns[$0])
            }
        }
    }
}
