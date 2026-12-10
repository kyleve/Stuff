import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullHeader: View {
    let reader: PullReader
    @Environment(\.reviewStyle) private var style
    @State private var expanded = false
    private var metadata: PullMetadata {
        reader.review.metadata
    }

    private var summary: PullSummary {
        metadata.summary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: style.diff.margin) {
            Text(
                "\(summary.id.repository)  #\(summary.id.number) · \(summary.draft ? "Draft" : summary.state.capitalized) · \(reader.review.diff.files.count) \(reader.review.diff.files.count == 1 ? "file" : "files")",
            )
            .font(.subheadline).foregroundStyle(.secondary)
            Text(verbatim: summary.title).font(.title.bold())
            Text(
                "\(summary.headRef) (\(reader.review.diff.head.prefix(8))) → \(summary.baseRef) (\(reader.review.diff.base.prefix(8)))",
            )
            .font(.footnote.monospaced()).foregroundStyle(.secondary).textSelection(.enabled)
            if let body = metadata.body, !body.isEmpty {
                let collapsible = body.count > 140 || body.contains("\n")
                Text(verbatim: body).lineLimit(expanded || !collapsible ? nil : 4)
                    .textSelection(.enabled)
                if collapsible {
                    Button(expanded ? "Show less" : "Full description") { expanded.toggle() }
                        .diffPill()
                }
            }
            if let issue = metadata.issue {
                Text(issue).font(.callout)
            }
            if let code = reader.code {
                PullDiscussionSummary(code: code)
            }
            stack
            plans
            if !reader.review.focus.isEmpty {
                DisclosureGroup("Review focus (\(reader.review.focus.count))") {
                    PullFocusList(reader: reader)
                }
            }
        }
        .padding(style.diff.margin)
    }

    @ViewBuilder private var stack: some View {
        if !metadata.stack.isEmpty {
            DisclosureGroup("Stack (\(metadata.stack.count))") {
                ForEach(metadata.stack) { member in
                    if member.id == summary.id {
                        Text("#\(member.id.number) · \(member.title) · Current").bold()
                    } else {
                        NavigationLink(
                            "#\(member.id.number) · \(member.title)",
                            value: ReviewPush.pull(member.id),
                        )
                    }
                }
            }
        }
    }

    @ViewBuilder private var plans: some View {
        if !reader.review.plans.isEmpty {
            DisclosureGroup("Plans (\(reader.review.plans.count))") {
                PullPlans(reader: reader)
            }
        }
    }
}

private struct PullDiscussionSummary: View {
    let code: CodeReader
    var body: some View {
        Button { code.open() } label: {
            if let feedback = code.feedback {
                let threads = feedback.threads.count
                let drafts = code.drafts.count
                Label(
                    "GitHub · \(threads) \(threads == 1 ? "thread" : "threads") · \(drafts) private \(drafts == 1 ? "draft" : "drafts")",
                    systemSymbol: .bubbleLeft,
                )
            } else {
                Text("Code discussion · GitHub status unavailable")
            }
        }
        .buttonStyle(.plain)
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
}

struct PullPlans: View {
    let reader: PullReader
    var open: ((ReviewDestination) -> Void)?

    var body: some View {
        ForEach(reader.review.plans.indices, id: \.self) { index in
            let plan = reader.review.plans[index]
            let title = [plan.series, plan.phase].compactMap(\.self)
                .joined(separator: " · ")
            if let target = plan.destination {
                if let open {
                    Button(title) { open(target) }
                } else {
                    NavigationLink(title, value: ReviewPush.plan(target))
                }
            } else {
                Text(verbatim: title)
            }
            if let issue = plan.issue {
                Text(verbatim: issue).font(.caption)
            }
        }
    }
}

struct PullFocusList: View {
    let reader: PullReader
    var body: some View {
        ForEach(reader.review.focus.indices, id: \.self) { i in
            let focus = reader.review.focus[i]
            if let file = focus.fileID, focus.issue == nil {
                Button(focus.reason) {
                    reader.go(reader.destination(file, side: focus.side, lines: focus.lines))
                }
            } else {
                Text(verbatim: focus.reason)
                Text(focus.issue ?? "No verified target").font(.caption)
            }
        }
    }
}
