import MrReviewAPI
import SwiftUI

struct CodeDraftList: View {
    @Bindable var code: CodeReader
    @State private var discarding: CodeDraft?
    var body: some View {
        Section("Private GitHub drafts (\(code.drafts.count))") {
            ForEach(code.editors.values.filter { $0.failure != nil || $0.saving }) { editor in
                Button("Recover local edits · " + editor.anchor.label) {
                    code.open(.editor(editor.id))
                }
            }
            ForEach(code.drafts, id: \.version) { draft in
                VStack(alignment: .leading) {
                    Toggle(isOn: Binding(
                        get: { code.selected.contains(draft.version) },
                        set: { selected in
                            if selected {
                                code.selected.insert(draft.version)
                            } else {
                                code.selected.remove(draft.version)
                            }
                        },
                    )) { Text(verbatim: draft.anchor.label) }.disabled(!code.eligible(draft))
                    if code.state?.unsynced
                        .contains(draft.version) ==
                        true
                    {
                        Text("Only on this device · Waiting for sync")
                    }
                    if code.held
                        .contains(draft.version)
                    {
                        Text("In a submission · Check delivery below")
                    }
                    if draft.anchor.target.comparison != code.review.diff.id {
                        Link(
                            "Open original comparison",
                            destination: draft.anchor.destination.url,
                        )
                    }
                    if code.drafts
                        .contains(where: { $0.id == draft.id && $0.version != draft.version })
                    {
                        Text("Separate version · \(draft.version.uuidString.prefix(8))")
                    }
                    ReviewExcerpt(source: draft.publicationBody)
                        .environment(\.reviewMarkdownLinks, .pull(draft.anchor))
                        .lineLimit(4).textSelection(.enabled)
                    Button(draft.threadID == nil ? "Edit draft" : "Edit reply") { code.edit(
                        draft.anchor,
                        thread: draft.threadID,
                        saved: draft,
                    ) }
                    .disabled(draft.anchor.target.comparison != code.review.diff.id)
                    Button("Discard draft", role: .destructive) { discarding = draft }
                        .disabled(code.busy || code.held.contains(draft.version) || code.state?
                            .unsynced.contains(draft.version) == true)
                }.buttonStyle(.borderless)
            }
            Button("Preview selected GitHub comments (\(code.selected.count))") { code.preview() }
                .disabled(!code.canPreview || code.busy)
        }
        .confirmationDialog("Discard this private version?", isPresented: Binding(
            get: { discarding != nil },
            set: {
                if !$0 {
                    discarding = nil
                }
            },
        ), presenting: discarding) { draft in
            Button("Discard", role: .destructive) { code.perform(.discard(draft.version)) }
        }
    }
}
