import MrReviewAPI
import MrReviewCore
import SwiftUI

extension DiscussionReader {
    var batchInputs: BatchInputs? {
        guard let summary, let discussion else { return nil }
        return BatchInputs(summary: summary, discussion: discussion)
    }

    var canPreviewBatch: Bool {
        summary != nil && connected && loadError == nil
    }
}

struct BatchList: View {
    let reader: DiscussionReader
    @State private var selected: Set<String>?
    @State private var preview: BatchPreview?
    @State private var loading = false
    @State private var error: (any Error)?

    var body: some View {
        List {
            if let inputs = reader.batchInputs {
                let included = selected ?? Set(inputs.items.map(\.id))
                ConversationSection(title: "Requests for the agent") {
                    if inputs.items
                        .isEmpty
                    {
                        Text("No pending batch items. You can still request publication.")
                    }
                    ForEach(inputs.items) { item in
                        Button {
                            var next = included
                            if !next.insert(item.id).inserted {
                                next.remove(item.id)
                            }
                            selected = next
                        } label: {
                            BatchRow(item: item, included: included.contains(item.id))
                        }
                        .accessibilityAddTraits(included.contains(item.id) ? .isSelected : [])
                    }
                    Button("Publication only") { selected = [] }
                    Button("Include all requests") { selected = Set(inputs.items.map(\.id)) }
                }
                if !inputs.interrupted.isEmpty {
                    ConversationSection(title: "Edits need review") {
                        ForEach(inputs.interrupted.indices, id: \.self) {
                            Text(inputs.interrupted[$0])
                        }
                    }
                }
                ConversationSection(title: "Review before sharing") {
                    Text(
                        "Choosing requests controls what the agent works on. Publication can also share other saved conversations, resolutions and guidance on the branch.",
                    )
                    if !reader.outbox.pending
                        .isEmpty
                    {
                        Text(
                            "Some sends still lack a receipt and may be missing from this preview.",
                        )
                    }
                    if let error {
                        Text((error as? DiscussionError)?
                            .localizedDescription ?? explanation(error))
                    }
                    if loading {
                        ProgressView("Preparing preview")
                    }
                    Button(included.isEmpty ? "Preview publication" : "Preview review and push") {
                        prepare(inputs, included)
                    }
                    .disabled(loading || !reader.canPreviewBatch)
                }
            } else {
                Text("Refresh to load the discussion.")
            }
        }
        .conversationList()
        .refreshable { await reader.reload() }
        .onChange(of: reader.summary != nil) {
            _, present in if !present {
                preview = nil
            }
        }
        .sheet(item: $preview) { value in
            if reader.summary != nil {
                BatchConfirmation(reader: reader, preview: value)
            }
        }
    }

    private func prepare(_ inputs: BatchInputs, _ selected: Set<String>) {
        loading = true
        error = nil
        Task {
            defer { loading = false }
            do {
                let batch = try await reader.session.previewBatch(
                    reader.reviewID,
                    requestIDs: selected.sorted(),
                )
                preview = BatchPreview(inputs: inputs, selected: selected, batch: batch)
            } catch { self.error = error }
        }
    }
}

private struct BatchRow: View {
    let item: BatchItem
    let included: Bool

    var body: some View {
        LabeledContent {
            Text(included ? "Included" : "Waiting")
        } label: {
            Text(item.label)
            Text(verbatim: item.body)
            if item.started {
                Text("Edits started")
            }
        }
    }
}
