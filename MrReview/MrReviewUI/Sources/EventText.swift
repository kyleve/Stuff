import MrReviewAPI
import SwiftUI

struct EventText: View {
    let event: DiscussionEvent

    var body: some View {
        VStack(alignment: .leading) {
            Text(event.action.title).font(.headline)
            Text(event.actor.label + " · " + event.timestamp).font(.caption)
            if let anchor = event.context?.anchor {
                Text(anchor.page + " · " + anchor.versionLabel).font(.caption)
                if case .reattach = event.action, let context = event.context {
                    PlacementPreview(anchor: anchor, source: context.excerpt)
                }
            }
            if event.isMessage,
               event.viewed == nil || event.viewed != event.context?.anchor.version
            {
                Text(event.viewedLabel).font(.caption)
            }
            if let follows = event
                .follows
            {
                Text("Follow-up to \(follows.prefix(8))").font(.caption)
            }
            if let guidance = event.guidance {
                Text(guidance.kind.rawValue.capitalized + " · " + guidance.scope.label)
                if let source = guidance.source {
                    Text("Source · " + source)
                }
                if let reason = guidance.reason {
                    Text("Reason · " + reason)
                }
            }
            if !event.body.isEmpty {
                Text(verbatim: event.body).textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contextMenu {
            Button("Copy entry ID") { UIPasteboard.general.string = event.id }
        }
    }
}

struct EventLinks: View {
    let reader: DiscussionReader
    let event: DiscussionEvent

    var body: some View {
        if let id = event.guidance?.promotedFrom,
           let thread = reader.discussion?.threads
               .first(where: { $0.events.contains { $0.id == id } }),
           let message = thread.events.first(where: { $0.id == id })
        {
            Button("From \(message.actor.label) · \(message.viewedLabel) · \(id.prefix(8))") {
                reader.open(.thread(thread.id), reveal: true)
            }
        }
        if case let .withdraw(_, _, _, replacement?) = event.action {
            Button("Open replacement") { reader.open(.note(replacement), reveal: true) }
        }
        ForEach(reader.discussion?.guidance.filter { note in
            note.events.contains { $0.guidance?.promotedFrom == event.id }
        } ?? []) { note in
            Button("Promoted · " + note.label) { reader.open(.note(note.id), reveal: true) }
        }
    }
}

extension DiscussionVersion {
    var label: String {
        revision.map { "Revision \($0.prefix(12))" } ?? "Draft \(digest.prefix(12))"
    }
}
