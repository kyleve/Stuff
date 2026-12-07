import MrReviewAPI
import SwiftUI

struct GuidanceDetail: View {
    let reader: DiscussionReader
    let note: GuidanceNote
    @State private var queueVersion: GuidanceNote?

    private var record: DiscussionDraft.Record {
        .init(id: note.id, expected: note.latest)
    }

    var body: some View {
        if let original = note.events.first?.context {
            OriginalPassage(reader: reader, context: original, detached: note.placement == nil)
        }
        if let effective = note.effective {
            Section("In force") {
                EventText(event: effective)
                EventLinks(reader: reader, event: effective)
            }
        }
        if let proposal = note.proposal {
            Section("Proposed · Awaiting your decision") {
                EventText(event: proposal)
                EventLinks(reader: reader, event: proposal)
                if reader.canWrite {
                    Button("Adopt…") { decide(.adopt, proposal) }
                    Button("Decline…") { decide(.decline, proposal) }
                }
            }
        }
        PendingRequests(
            reader: reader,
            id: note.id,
            latest: note.latest,
            events: note.events,
            pending: note.pending,
            editsNeedReview: note.editsNeedReview,
        )
        if reader.canWrite {
            Section("Owner actions") {
                if let wording = note.proposal ?? note.effective {
                    Button("Amend…") { amend(wording) }
                    Button("Withdraw…") { decide(.withdraw, wording) }
                    Button("Replace with another note…") { decide(.supersede, wording) }
                }
                if note.anchor != nil {
                    Button("Reattach…") { reader.reattach(id: note.id, latest: note.latest) }
                }
                if note.effective != nil {
                    Button("Include in next edit pass…") { queueVersion = note }
                }
            }
            .disabled(reader.sending)
            .sheet(item: $queueVersion) { captured in
                QueueGuidance(note: captured) {
                    reader.submit(.queueEdit(noteID: captured.id, expected: captured.latest))
                    queueVersion = nil
                }
            }
        }
        Section("Full history") {
            ForEach(note.events) { event in
                EventText(event: event)
                EventLinks(reader: reader, event: event)
            }
        }
    }

    private func decide(_ action: DiscussionDraft.Decision, _ event: DiscussionEvent) {
        reader.compose(DiscussionDraft(
            purpose: .decide(action, record),
            body: event.body,
            kind: event.guidance?.kind ?? .requirement,
            scope: event.guidance?.scope ?? .series,
        ))
    }

    private func amend(_ event: DiscussionEvent) {
        guard let wording = event.guidance else { return }
        reader.compose(DiscussionDraft(
            purpose: .guidance(editing: record, promotedFrom: nil),
            anchor: note.anchor,
            excerpt: note.events
                .last { $0.context?.anchor == note.anchor }?.context?
                .excerpt ?? "",
            paragraphAccepted: true,
            body: event.body,
            kind: wording.kind,
            scope: wording.scope,
            source: wording.source ?? "",
        ))
    }
}

private struct QueueGuidance: View {
    let note: GuidanceNote
    let confirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let effective = note.effective {
                    EventText(event: effective)
                }
                Text("Include this version and scope in the next batch you request.")
            }
            .navigationTitle("Queue a plan edit?")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Include", action: confirm) }
            }
        }
    }
}
