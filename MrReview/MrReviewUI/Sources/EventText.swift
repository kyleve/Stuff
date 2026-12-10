import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct EventText: View {
    let event: DiscussionEvent
    var promote: (() -> Void)?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading) {
            EventAuthor(event: event, promote: promote)
            EventContext(event: event)
            if !event.body.isEmpty {
                Text(verbatim: event.body)
                    .lineSpacing(style.discussion.lineSpacing)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contextMenu {
            Button("Copy entry ID") { UIPasteboard.general.string = event.id }
        }
    }
}

private struct EventAuthor: View {
    let event: DiscussionEvent
    let promote: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading) {
                Text(event.actor.label).font(.headline)
                Text(event.action.title + " · " + event.timestamp)
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Menu {
                if let promote {
                    Button("Promote to guidance", action: promote)
                }
                if let anchor = event.context?.anchor {
                    Text(anchor.page + " · " + anchor.versionLabel)
                }
                Button("Copy entry ID") { UIPasteboard.general.string = event.id }
            } label: { Label("Entry actions", systemSymbol: .ellipsis) }
                .labelStyle(.iconOnly).buttonStyle(.borderless).tint(.secondary)
        }
    }
}

private struct EventContext: View {
    let event: DiscussionEvent

    var body: some View {
        if case .reattach = event.action, let context = event.context {
            Text(context.anchor.page + " · " + context.anchor.versionLabel).font(.caption)
            PlacementPreview(
                anchor: context.anchor,
                source: context.excerpt,
                code: context.kind == .code,
            )
        }
        if event.isMessage, event.viewed == nil || event.viewed != event.context?.anchor.version {
            Text(event.viewedLabel).font(.caption).foregroundStyle(.secondary)
        }
        if let follows = event.follows {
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
