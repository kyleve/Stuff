import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct CodeDraftList: View {
    let code: CodeReader
    @State private var confirmation = Confirmation()

    private struct Confirmation {
        var draft: CodeDraft?
        var presented: Bool {
            get { draft != nil }
            set {
                if !newValue {
                    draft = nil
                }
            }
        }
    }

    @Environment(\.reviewStyle) private var style

    var body: some View {
        let pending = code.editors.values.filter { editor in
            editor.hasPendingEdits && !code.drafts.contains { editor.owns($0.version) }
        }
        if !pending.isEmpty || !code.drafts.isEmpty {
            LazyVStack(alignment: .leading, spacing: style.conversation.spacing) {
                Button { code.draftsExpanded.toggle() } label: {
                    HStack(spacing: style.conversation.spacing) {
                        Label(
                            "Private drafts · \(pending.count + code.drafts.count)",
                            systemSymbol: .lock,
                        )
                        Spacer()
                        Image(systemSymbol: code.draftsExpanded ? .chevronDown : .chevronForward)
                    }
                    .font(style.conversation.sourceTitle)
                    .padding(.horizontal, style.conversation.surfaceInset)
                    .frame(minHeight: style.conversation.target)
                    .background(
                        style.conversation.fill,
                        in: .rect(cornerRadius: style.conversation.sourceRadius),
                    )
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityValue(code.draftsExpanded ? "Expanded" : "Collapsed")
                if code.draftsExpanded {
                    ForEach(pending) { editor in
                        Button("Continue editing · " + editor.anchor.label) {
                            code.resume(editor)
                        }
                    }
                    ForEach(code.drafts, id: \.version) { draft in
                        CodeDraftRow(code: code, draft: draft) {
                            confirmation.draft = draft
                        }
                    }
                    if !code.selected.isEmpty {
                        Button(
                            "Preview selected (\(code.selected.count))",
                            systemSymbol: .arrowRight,
                        ) {
                            code.preview()
                        }
                        .disabled(!code.canPreview || code.busy)
                        .buttonStyle(DiscussionActionStyle())
                    }
                }
            }
            .confirmationDialog(
                "Discard this private version?",
                isPresented: $confirmation.presented,
                presenting: confirmation.draft,
            ) { draft in
                Button("Discard", role: .destructive) { code.perform(.discard(draft.version)) }
            }
        }
    }
}
