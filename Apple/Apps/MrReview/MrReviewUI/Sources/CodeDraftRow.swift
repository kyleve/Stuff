import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct CodeDraftRow: View {
    let code: CodeReader
    let draft: CodeDraft
    let discard: () -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.conversation.spacing) {
            DraftSelection(code: code, draft: draft)
            ReviewExcerpt(source: draft.publicationBody)
                .environment(\.reviewMarkdownLinks, .pull(draft.anchor))
                .lineLimit(4).textSelection(.enabled)
            DraftWarnings(code: code, draft: draft)
                .font(ReviewFont.caption)
            HStack {
                Menu {
                    Button("Discard draft…", role: .destructive, action: discard)
                        .disabled(code.busy || code.editing(draft) || code.held
                            .contains(draft.version) ||
                            (code.state?.unsynced.contains(draft.version) == true && code
                                .refusal(for: draft) == nil))
                } label: {
                    Label("Draft actions", systemSymbol: .ellipsis).labelStyle(.iconOnly)
                }
                .menuIndicator(.hidden)
                Spacer()
                Button(draft.threadID == nil ? "Edit draft" : "Edit reply") {
                    code.edit(draft.anchor, thread: draft.threadID, saved: draft)
                }
                .disabled(draft.anchor.target.comparison != code.review.diff.id)
            }
            .buttonStyle(DiscussionActionStyle())
        }
        .discussionEditor()
    }
}

private struct DraftSelection: View {
    let code: CodeReader
    let draft: CodeDraft
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let selected = code.selected.contains(draft.version)
        let location = code.displayAnchor(for: draft, in: code.feedback?.threads ?? [])?.label ??
            draft.anchor.path + " · Thread location unavailable"
        Button {
            if selected {
                code.selected.remove(draft.version)
            } else {
                code.selected.insert(draft.version)
            }
        } label: {
            Label(location, systemSymbol: selected ? .checkmarkCircleFill : .circle)
                .font(style.conversation.label)
                .multilineTextAlignment(.leading)
                .frame(
                    maxWidth: .infinity,
                    minHeight: style.conversation.target,
                    alignment: .leading,
                )
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.tint)
        .accessibilityLabel("Include in preview, \(location)")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .disabled(!selected && !code.eligible(draft))
    }
}

private struct DraftWarnings: View {
    let code: CodeReader
    let draft: CodeDraft

    var body: some View {
        if code.editing(draft) {
            Text("Unsaved edits · Save or cancel before previewing.")
        }
        if let problem = code.refusal(for: draft) {
            Text(verbatim: problem.message)
        } else if code.state?.unsynced.contains(draft.version) == true {
            Text("Only on this device · Waiting for sync")
        }
        if code.held.contains(draft.version) {
            Text("In a submission · Check delivery history")
        }
        if draft.anchor.target.comparison != code.review.diff.id {
            Link("Open original comparison", destination: draft.anchor.destination.url)
        }
        if code.drafts.contains(where: { $0.id == draft.id && $0.version != draft.version }) {
            Text("Separate version · \(draft.version.uuidString.prefix(8))")
        }
    }
}
