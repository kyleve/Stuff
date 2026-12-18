import MrReviewAPI
import SwiftUI

struct GuidanceDetail: View {
    let reader: DiscussionReader
    let note: GuidanceNote
    @State private var queueVersion: GuidanceNote?

    var body: some View {
        if let original = note.events.first?.context {
            OriginalPassage(reader: reader, context: original, detached: note.placement == nil)
        }
        if let effective = note.effective {
            Section("In force") {
                if let target = note.target(for: effective) {
                    GuidanceTarget(context: target)
                }
                EventText(event: effective)
                EventLinks(reader: reader, event: effective)
            }
        }
        if let proposal = note.proposal {
            Section("Proposed · Awaiting your decision") {
                if let target = note.target(for: proposal) {
                    GuidanceTarget(context: target)
                }
                EventText(event: proposal)
                EventLinks(reader: reader, event: proposal)
                if reader.summary != nil {
                    Button("Adopt proposal…") { decide(.adopt, proposal) }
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
        if reader.summary != nil {
            Section("Owner actions") {
                if let wording = note.proposal ?? note.effective {
                    Button("Amend…") { decide(nil, wording) }
                }
                if let current = note.effective ?? note.proposal {
                    Button("Withdraw…") { decide(.withdraw, current) }
                    Button("Replace with another note…") { decide(.supersede, current) }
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

    private func decide(_ action: DiscussionDraft.Decision?, _ event: DiscussionEvent) {
        if let form = note.draft(for: event, decision: action) {
            reader.compose(form)
        }
    }
}

private struct GuidanceTarget: View {
    let context: DiscussionContext

    var body: some View {
        VStack(alignment: .leading) {
            Text(context.anchor.page + " · " + context.anchor.versionLabel).font(ReviewFont.caption)
            PlacementPreview(anchor: context.anchor, source: context.excerpt)
        }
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
                    if let target = note.target(for: effective) {
                        GuidanceTarget(context: target)
                    }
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
