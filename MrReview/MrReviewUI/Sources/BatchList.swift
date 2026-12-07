import MrReviewAPI
import SwiftUI

struct BatchList: View {
    let reader: DiscussionReader

    var body: some View {
        List {
            if let discussion = reader.discussion {
                Section("Pending batch items") {
                    ForEach(discussion.threads) { thread in
                        if thread.editsNeedReview {
                            Text("Edits need review · " + thread.label)
                        }
                        ForEach(thread.pending.filter { $0.handler == .batch }) { request in
                            Button(thread.events.first { $0.id == request.id }?.body ?? thread
                                .label)
                            {
                                reader.open(.thread(thread.id), reveal: true)
                            }
                        }
                    }
                }
                Section("Requested guidance edits") {
                    ForEach(discussion.guidance) { note in
                        if note.editsNeedReview {
                            Text("Edits need review · " + note.label)
                        }
                        if !note.pending.isEmpty {
                            Button(note.label) { reader.open(.note(note.id), reveal: true) }
                        }
                    }
                }
                Section("Publication") {
                    Text(
                        "Commit and push unverified. The checkout may contain unpublished discussion, guidance and resolutions.",
                    )
                }
            }
        }
    }
}
