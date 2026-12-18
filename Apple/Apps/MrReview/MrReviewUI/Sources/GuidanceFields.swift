import MrReviewAPI
import SwiftUI

struct GuidanceFields: View {
    let reader: DiscussionReader
    @Bindable var editor: DiscussionComposer
    let editing: Bool
    let promoted: String?

    var body: some View {
        Section("Guidance") {
            if let promoted {
                if let message = reader.discussion?.threads.lazy.flatMap(\.events)
                    .first(where: { $0.id == promoted })
                {
                    Text("From \(message.actor.label) · \(message.viewedLabel)")
                }
                Text(
                    "Copies message \(promoted.prefix(8)) with its original author and version. Check the wording for everyone who reads the branch.",
                )
            }
            TextField("Advice or decision", text: $editor.form.body, axis: .vertical)
                .lineLimit(3...)
            Picker("Kind", selection: $editor.form.kind) {
                Text("Hint").tag(GuidanceKind.hint)
                Text("Preference").tag(GuidanceKind.preference)
                Text("Requirement").tag(GuidanceKind.requirement)
            }
            Picker("Applies to", selection: $editor.form.scope) {
                Text("Whole plan").tag(GuidanceScope.series)
                if editor.form.anchor != nil {
                    Text("Selected passage").tag(GuidanceScope.target)
                }
                ForEach(reader.display?.reader.content.pages ?? []) { page in
                    Text(page.path).tag(GuidanceScope.page(page.path))
                }
            }
            TextField("Source (optional)", text: $editor.form.source, axis: .vertical)
            TextField(
                editing ? "Reason for change" : "Reason (optional)",
                text: $editor.form.reason,
                axis: .vertical,
            )
            if editor.form.kind == .requirement {
                Text(
                    "Saving as owner makes this requirement binding for \(editor.form.scope.label).",
                )
            }
            Text(
                "Saving guidance leaves the batch unchanged. To request an edit, open the saved note and choose Include in next edit pass.",
            )
        }
    }
}
