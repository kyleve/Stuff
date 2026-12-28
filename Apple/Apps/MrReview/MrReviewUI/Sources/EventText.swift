import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct EventText: View {
    let event: DiscussionEvent
    var promote: (() -> Void)?
    @Environment(\.reviewStyle) private var style
    @Environment(\.discussionReader) private var reader
    @Environment(\.openURL) private var openURL
    @Environment(\.revealReview) private var revealReview

    var body: some View {
        VStack(alignment: .leading, spacing: style.conversation.spacing) {
            EventAuthor(event: event, promote: promote)
            EventContext(event: event)
            if !event.body.isEmpty {
                let action = reader?.messageLinkAction(for: event, reveal: revealReview)
                ReviewProse(source: event.body)
                    .environment(\.reviewMarkdownLinks, action == nil ? .web : .plan)
                    .environment(\.openURL, action ?? openURL)
            }
            if event.isMessage {
                MessageReceipt(event: event)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contextMenu {
            Button("Copy entry ID") { UIPasteboard.general.string = event.id }
        }
    }
}

extension DiscussionReader {
    func messageLinkAction(
        for event: DiscussionEvent,
        reveal: (@MainActor () -> Void)?,
    ) -> OpenURLAction? {
        guard let display, let anchor = messageAnchor(for: event) else { return nil }
        // A follow-up can discuss a different version from its thread's original passage.
        // Only the matching source can supply a directory for a relative link.
        guard !event.isMessage || event.viewed == anchor.version else { return nil }
        let earlier: Bool
        let content: ReviewContent
        if display.revision?.id == anchor.revision, display.reader.content.digest == anchor.digest {
            earlier = false
            content = display.reader.content
        } else if display.showingChanges, display.earlier?.id == anchor.revision,
                  let before = display.before, before.digest == anchor.digest
        {
            earlier = true
            content = before
        } else {
            return nil
        }
        guard let page = content.pages.first(where: { $0.path == anchor.page }) else { return nil }
        return OpenURLAction { url in
            if MarkdownTarget.isWeb(url) {
                return .systemAction(url)
            }
            reveal?()
            if display.showingChanges {
                return display.comparison.follow(url, from: page, earlier: earlier, in: display)
            }
            return display.reader.follow(PlanLinkTarget.resolve(url, from: page, in: content))
        }
    }

    private func messageAnchor(for event: DiscussionEvent) -> DiscussionAnchor? {
        if let context = event.context {
            return context.anchor
        }
        switch event.action {
            case let .post(anchor, _, _, _, _, _, _): return anchor
            case let .reply(threadID, requestID, _, _, _):
                // Resolve an agent's reply against the exact question it answered.
                let thread = discussion?.threads.first { $0.id == threadID } ??
                    earlier?.threads.first { $0.id == threadID }
                guard let question = thread?.events.first(where: { $0.id == requestID }),
                      case let .post(anchor, _, _, _, _, _, _) = question.action else { return nil }
                return anchor
            default: return nil
        }
    }
}

private struct EventAuthor: View {
    let event: DiscussionEvent
    let promote: (() -> Void)?

    var body: some View {
        HStack {
            DiscussionByline(
                author: event.actor.label,
                role: event.actor.bylineRole,
                timestamp: event.timestamp,
            )
            EventMenu(event: event, promote: promote)
        }
        if !event.isMessage {
            Text(event.action.title).font(ReviewFont.caption).foregroundStyle(.secondary)
        }
    }
}

extension DiscussionActor {
    var bylineRole: DiscussionByline.Role {
        switch self {
            case .owner: .reviewer
            case .agent: .agent
        }
    }
}

private struct EventMenu: View {
    let event: DiscussionEvent
    let promote: (() -> Void)?

    var body: some View {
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

private struct MessageReceipt: View {
    let event: DiscussionEvent
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let differentVersion = event.viewed == nil || event.viewed != event.context?.anchor.version
        let detail = differentVersion ? event.action.title + " · " + event.viewedLabel : event
            .action.title
        Text(verbatim: detail)
            .font(style.conversation.metadata)
            .foregroundStyle(style.conversation.metadataColor)
    }
}

private struct EventContext: View {
    let event: DiscussionEvent

    var body: some View {
        if case .reattach = event.action, let context = event.context {
            Text(context.anchor.page + " · " + context.anchor.versionLabel).font(ReviewFont.caption)
            PlacementPreview(
                anchor: context.anchor,
                source: context.excerpt,
                code: context.kind == .code,
            )
        }
        if let follows = event.follows {
            Text("Follow-up to \(follows.prefix(8))").font(ReviewFont.caption)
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
