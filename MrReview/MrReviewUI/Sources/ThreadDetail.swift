import MrReviewAPI
import SwiftUI

struct ThreadDetail: View {
    let reader: DiscussionReader
    let thread: ReviewThread
    @State private var resolving: ReviewThread?

    var body: some View {
        if let original = thread.events.first?.context {
            OriginalPassage(reader: reader, context: original, detached: thread.placement == nil)
        }
        Section(thread.resolved ? "Resolved" : "Open") {
            ForEach(thread.events) { event in
                EventText(event: event)
                EventLinks(reader: reader, event: event)
                if event.isMessage {
                    AnswerHistory(reader: reader, threadID: thread.id, messageID: event.id)
                }
                if reader.summary != nil, event.isMessage {
                    Button("Promote to guidance") {
                        let original = thread.events.prefix { $0.id != event.id }
                            .compactMap(\.context).last
                        let context = event
                            .context ?? original
                        reader.compose(DiscussionDraft(
                            purpose: .guidance(editing: nil, promotedFrom: event.id),
                            anchor: context?.anchor ?? thread.anchor,
                            excerpt: context?.excerpt ?? "",
                            paragraphAccepted: true,
                            body: event.body,
                            scope: .target,
                        ))
                    }
                }
            }
        }
        PendingRequests(
            reader: reader,
            id: thread.id,
            latest: thread.latest,
            events: thread.events,
            pending: thread.pending,
            editsNeedReview: thread.editsNeedReview,
        )
        if reader.summary != nil {
            Section {
                if thread.resolved {
                    Button("Reopen") { reader.submit(.reopen(
                        threadID: thread.id,
                        expected: thread.latest,
                    )) }
                    Text("Request any cancelled work again after reopening.").font(.footnote)
                } else {
                    Button("Reply") { reader.reply(to: thread) }
                    Button("Resolve…") { resolving = thread }
                }
                Button("Reattach…") { reader.reattach(id: thread.id, latest: thread.latest) }
            }
            .disabled(reader.sending)
            .sheet(item: $resolving) { captured in
                ResolveThread(thread: captured) {
                    reader.submit(.resolve(threadID: captured.id, expected: captured.latest))
                    resolving = nil
                }
            }
        }
    }
}

private struct ResolveThread: View {
    let thread: ReviewThread
    let confirm: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Text("The conversation stays in the plan. Reopen it to reply again.")
                if !thread.pending.isEmpty {
                    Section("Resolving cancels these requests") {
                        ForEach(thread.pending) { request in
                            Text(thread.events.first { $0.id == request.id }?.body ?? request.id)
                        }
                    }
                }
            }
            .navigationTitle("Resolve thread?")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Resolve", action: confirm) }
            }
        }
    }
}
