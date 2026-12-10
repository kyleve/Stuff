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
        VStack(alignment: .leading, spacing: style.reader.spacing) {
            Text(verbatim: summary.title).font(.title2.bold())
            Text(
                "\(summary.id.repository) · \(summary.draft ? "Draft" : summary.state) · \(reader.review.diff.files.count) \(reader.review.diff.files.count == 1 ? "file" : "files")",
            )
            Text(
                "\(summary.headRef) (\(reader.review.diff.head.prefix(8))) → \(summary.baseRef) (\(reader.review.diff.base.prefix(8)))",
            )
            .font(.caption.monospaced()).textSelection(.enabled)
            if let body = metadata.body, !body.isEmpty {
                let collapsible = body.count > 140 || body.contains("\n")
                Text(verbatim: body).lineLimit(expanded || !collapsible ? nil : 4)
                    .textSelection(.enabled)
                if collapsible {
                    Button(expanded ? "Show less" : "Full description") { expanded.toggle() }
                }
            }
            if let issue = metadata.issue {
                Text(issue).font(.callout)
            }
            if let code = reader.code {
                Button {
                    code.open()
                } label: {
                    if let feedback = code.feedback {
                        let threads = feedback.threads.count
                        let drafts = code.drafts.count
                        Text(
                            "GitHub · \(threads) \(threads == 1 ? "thread" : "threads") · \(drafts) private \(drafts == 1 ? "draft" : "drafts")",
                        )
                    } else {
                        Text("Code discussion · GitHub status unavailable")
                    }
                }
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
