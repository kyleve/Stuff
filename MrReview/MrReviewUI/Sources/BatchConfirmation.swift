import MrReviewAPI
import SwiftUI
import UIKit

struct BatchConfirmation: View {
    let reader: DiscussionReader
    let preview: BatchPreview
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Checkout") {
                    Text(preview.inputs.series)
                    Text("Branch · " + preview.batch.branch)
                    Text("Latest draft · " + String(preview.inputs.draft.prefix(12)))
                    Text("Checkout and branch · " + (preview.inputs.registration ?? "Unknown"))
                        .font(ReviewFont.caption.monospaced()).textSelection(.enabled)
                }
                Section("Work requested") {
                    if preview.selected
                        .isEmpty
                    {
                        Text("Publication only. Leave pending requests untouched.")
                    }
                    ForEach(preview.inputs.items
                        .filter { preview.selected.contains($0.id) })
                    { item in
                        VStack(alignment: .leading) {
                            Text(item.label).font(ReviewFont.headline)
                            Text(verbatim: item.body)
                        }
                    }
                }
                Section("What the push can share") {
                    Text(
                        "The preview covers the whole series, including unselected discussion and immediate replies. The agent checks Git for the exact changes before publication.",
                    )
                    DisclosureGroup("Discussion and guidance (\(preview.inputs.records.count))") {
                        ForEach(preview.inputs.records) { record in
                            DisclosureGroup(record.label) {
                                ForEach(record.events) { event in EventText(event: event) }
                            }
                        }
                    }
                    DisclosureGroup(
                        "Reviewed files, including unchanged files (\(preview.batch.files.count))",
                    ) {
                        ForEach(preview.batch.files, id: \.self) {
                            Text(verbatim: $0).font(ReviewFont.caption.monospaced())
                        }
                    }
                }
                if !preview.batch.removedInputs.isEmpty {
                    Section("Files removed from the plan") {
                        ForEach(preview.batch.removedInputs.keys.sorted(), id: \.self) { path in
                            Text(verbatim: path).font(ReviewFont.callout.monospaced())
                                .textSelection(.enabled)
                        }
                    }
                }
                BatchDelivery(reader: reader, preview: preview)
            }
            .navigationTitle("Confirm review and push")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

private struct BatchDelivery: View {
    let reader: DiscussionReader
    let preview: BatchPreview
    @State private var copiedRequest: String?
    @State private var copyIssue: String?

    var body: some View {
        Section("Deliver the request") {
            if !reader.outbox.pending.isEmpty {
                Text(
                    "Some sends on this device still lack a receipt. Check the preview carefully. Only the versions shown here are covered.",
                )
            }
            ForEach(preview.problems.indices, id: \.self) { Text(preview.problems[$0]) }
            if reader.canPreviewBatch, let request = preview.request(current: reader.batchInputs) {
                Text(request).font(ReviewFont.footnote).textSelection(.enabled)
                Text(
                    "Paste the request into your planning chat, or use the Mac command to send it to the linked Codex conversation. Check the conversation before sending it again.",
                )
                Button("Copy batch request") {
                    guard reader.canPreviewBatch,
                          preview.request(current: reader.batchInputs) == request else { return }
                    UIPasteboard.general.string = request
                    copiedRequest = request
                    copyIssue = nil
                    let copy = InboxCopy(
                        reviewID: reader.reviewID,
                        batchID: preview.batch.id,
                        requests: preview.batch.requestIDs,
                    )
                    Task {
                        do { try await reader.session.copied(copy) }
                        catch { copyIssue = explanation(error) }
                    }
                }
                if copiedRequest == request {
                    Text("Batch request copied. Check the conversation for delivery.")
                    if let copyIssue {
                        Text("The inbox could not confirm the copy. " + copyIssue)
                    }
                }
            } else {
                Text("Refresh and preview again before copying.")
            }
        }
    }
}
