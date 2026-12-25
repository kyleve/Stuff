import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullHeader: View {
    let reader: PullReader
    @Environment(\.reviewStyle) private var style
    @Environment(\.libraryNavigation) private var navigation
    @Environment(\.reviewShelf) private var shelf
    private var metadata: PullMetadata {
        reader.review.metadata
    }

    private var summary: PullSummary {
        metadata.summary
    }

    var body: some View {
        VStack(alignment: .leading, spacing: style.diff.margin) {
            VStack(alignment: .leading, spacing: style.diff.headingGap) {
                PullTitle(summary: summary, files: reader.review.diff.files.count)
                Text(
                    "\(summary.headRef) (\(reader.review.diff.head.prefix(8))) → \(summary.baseRef) (\(reader.review.diff.base.prefix(8)))",
                )
                .font(ReviewFont.footnote.monospaced())
                .textSelection(.enabled)
            }
            .foregroundStyle(style.deck.muted)
            if let body = metadata.body, !body.isEmpty {
                ReviewProse(source: body, disclosure: reader.descriptionState)
                    .environment(\.reviewMarkdownLinks, .pull(summary))
            }
            if let issue = metadata.issue {
                Text(issue).font(ReviewFont.callout)
            }
            if let code = reader.code {
                PullDiscussionSummary(code: code)
            }
            stack
            plans
            if !reader.review.focus.isEmpty {
                DisclosureGroup {
                    PullFocusList(reader: reader)
                } label: {
                    Label("Review focus (\(reader.review.focus.count))", systemSymbol: .scope)
                        .font(style.diff.groupTitle)
                        .foregroundStyle(style.mark.tint)
                }
            }
        }
        .frame(maxWidth: style.reader.width, alignment: .leading)
        .padding(.horizontal, style.diff.margin)
        .padding(.vertical, style.diff.headingGap)
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder private var stack: some View {
        if !metadata.stack.isEmpty {
            DisclosureGroup {
                ForEach(metadata.stack) { member in
                    if member.id == summary.id {
                        Text("#\(member.id.number) · \(member.title) · Current").bold()
                    } else {
                        Button("#\(member.id.number) · \(member.title)") {
                            guard let navigation else { return }
                            shelf?.openMember(
                                member.id,
                                from: navigation,
                                registration: reader.review.repository.registration,
                            )
                        }
                    }
                }
            } label: {
                Text("Stack (\(metadata.stack.count))").font(style.diff.groupTitle)
            }
        }
    }

    @ViewBuilder private var plans: some View {
        if !reader.review.plans.isEmpty {
            DisclosureGroup {
                PullPlans(reader: reader) { navigation?.path.append(.plan($0)) }
            } label: {
                Text("Plans (\(reader.review.plans.count))").font(style.diff.groupTitle)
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
        .font(ReviewFont.subheadline.weight(.semibold))
        .foregroundStyle(Color.accentColor)
    }
}

struct PullPlans: View {
    let reader: PullReader
    let open: (ReviewDestination) -> Void

    var body: some View {
        ForEach(reader.review.plans.indices, id: \.self) { index in
            let plan = reader.review.plans[index]
            let title = [plan.series, plan.phase].compactMap(\.self)
                .joined(separator: " · ")
            if let target = plan.destination {
                Button(title) { open(target) }
            } else {
                Text(verbatim: title)
            }
            if let issue = plan.issue {
                Text(verbatim: issue).font(ReviewFont.caption)
            }
        }
    }
}

struct PullFocusList: View {
    let reader: PullReader
    var body: some View {
        ForEach(reader.review.focus.indices, id: \.self) { i in
            let focus = reader.review.focus[i]
            VStack(alignment: .leading) {
                if let id = focus.fileID, focus.issue == nil, let section = reader.section(id) {
                    Button(location(section.file, focus), systemSymbol: .scope) {
                        reader.go(reader.destination(id, side: focus.side, lines: focus.lines))
                    }
                    .font(ReviewFont.subheadline.weight(.semibold))
                    .buttonStyle(.borderless)
                    .accessibilityHint("Jump to this change in the review")
                } else {
                    Text(focus.issue ?? "No verified target").font(ReviewFont.caption)
                        .foregroundStyle(.secondary)
                }
                PullFocusText(reason: focus.reason, summary: reader.review.metadata.summary)
            }
            .accessibilityElement(children: .contain)
        }
    }

    private func location(_ file: PullFile, _ focus: PullFocus) -> String {
        let path = reader.displayPath(file)
        guard let lines = focus.lines, let side = focus.side else { return path }
        if let blob = file[side], blob.path != file.path {
            // A question about the old side of a rename cites the original name.
            return side.location(blob.path, lines: lines)
        }
        return side.location(path, lines: lines)
    }
}
