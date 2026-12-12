import SwiftUI

struct AttachmentFields: View {
    let reader: DiscussionReader
    @Bindable var editor: DiscussionComposer

    var body: some View {
        if let anchor = editor.form.anchor {
            Section("Attached to") {
                Text(anchor.page + " · " + anchor.versionLabel)
                PlacementPreview(anchor: anchor, source: editor.form.excerpt)
                if editor.form.needsParagraphChoice {
                    Text(
                        "Only the paragraph can be located reliably. Keep the selected quote and highlight the entire paragraph?",
                    )
                    Button("Attach to this paragraph") { editor.form.paragraphAccepted = true }
                    Button("Select again") { reader.pickTarget() }
                    Button("Cancel") { reader.browse(.drafts) }
                } else if editor.form.canRetarget {
                    Button("Choose a different passage") { reader.pickTarget() }
                }
            }
        } else if case .reattach = editor.form.purpose {
            Button("Choose a passage") { reader.pickTarget() }
        }
    }
}

struct DecisionFields: View {
    let reader: DiscussionReader
    @Bindable var editor: DiscussionComposer
    let decision: DiscussionDraft.Decision

    var body: some View {
        if decision != .reconcile {
            Section(editor.form.kind.rawValue.capitalized + " · " + editor.form.scope.label) {
                Text(editor.form.body)
                if !editor.form.source.isEmpty {
                    Text("Source · " + editor.form.source)
                }
            }
        }
        if decision == .supersede {
            Picker("Replacement", selection: $editor.form.replacement) {
                Text("Choose a note").tag(String?.none)
                ForEach(reader.discussion?.guidance.filter { $0.effective != nil } ?? []) {
                    Text($0.label).tag(Optional($0.id))
                }
            }
        }
        TextField("Reason", text: $editor.form.reason, axis: .vertical)
    }
}
