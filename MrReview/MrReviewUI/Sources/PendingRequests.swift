import MrReviewAPI
import SwiftUI

struct PendingRequests: View {
    let reader: DiscussionReader
    let id: String
    let latest: String
    let events: [DiscussionEvent]
    let pending: [DiscussionRequest]
    let editsNeedReview: Bool

    var body: some View {
        if editsNeedReview {
            Section("Edits need review") {
                Text("Check work already underway before deciding what to keep.")
                if reader.summary != nil {
                    Button("Review edits…") {
                        reader.compose(DiscussionDraft(purpose: .decide(
                            .reconcile,
                            .init(id: id, expected: latest),
                        )))
                    }
                }
            }
        }
        if !pending.isEmpty {
            Section("Pending requests") {
                ForEach(pending) { request in
                    Text(request.handler == .batch ? "Batch" : "Ask now").font(ReviewFont.headline)
                    Text(events.first { $0.id == request.openingID && $0.guidance != nil }?
                        .body ?? events.first { $0.id == request.id }?.body ?? request.id)
                    if request.started {
                        Text("Edits started")
                    }
                    if reader.summary != nil {
                        if let message = events.first(where: { $0.id == request.id }),
                           message.isMessage
                        {
                            RequestAssignment(
                                reader: reader,
                                threadID: id,
                                request: request,
                                message: message.body,
                            )
                        }
                        Button("Withdraw request", role: .destructive) {
                            reader.submit(.cancel(
                                recordID: id,
                                expected: latest,
                                requestID: request.id,
                            ))
                        }
                    }
                }
            }
        }
    }
}
