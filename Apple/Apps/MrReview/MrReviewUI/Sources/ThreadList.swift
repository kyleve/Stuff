import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct ThreadList: View {
    let reader: DiscussionReader
    @State private var filter = Filter.all
    @State private var query = ""

    private enum Filter: String, CaseIterable {
        case all = "All"
        case open = "Open"
        case resolved = "Resolved"
        case detached = "Needs placement"
    }

    private var threads: [ReviewThread] {
        (reader.discussion?.threads ?? []).filter { thread in
            guard reader.choices?.contains(.thread(thread.id)) != false,
                  query.isEmpty || thread.anchor.page.localizedCaseInsensitiveContains(query)
                  || thread.events
                  .contains(where: { $0.body.localizedCaseInsensitiveContains(query) })
            else { return false }
            switch filter {
                case .all: return true
                case .open: return !thread.resolved
                case .resolved: return thread.resolved
                case .detached: return thread.placement == nil
            }
        }
    }

    private var hasGuidance: Bool {
        reader.choices?.contains(where: {
            if case .note = $0 {
                true
            } else {
                false
            }
        }) == true
    }

    var body: some View {
        List {
            if let discussion = reader.discussion {
                PlanDiscussionSearch(query: $query, prompt: "Find a message or page")
                ThreadFilterBar(discussion: discussion, filter: $filter)
                    .listRowSeparator(.hidden)
                ForEach(discussion.issues.indices, id: \.self) {
                    Text(discussion.issues[$0]).textSelection(.enabled)
                }
                let matches = threads
                ForEach(matches) { thread in
                    Button { reader.open(.thread(thread.id), reveal: true) } label: {
                        PlanThreadSummary(thread: thread)
                    }
                    .buttonStyle(.plain)
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
                }
                if matches.isEmpty {
                    Text("No matching discussions.").foregroundStyle(.secondary)
                }
                if hasGuidance {
                    Button("See guidance here") { reader.list = .guidance }
                }
            } else {
                Text("Discussion unavailable. Refresh to check again.")
            }
        }
        .conversationList()
        .refreshable { await reader.reload() }
    }

    private struct ThreadFilterBar: View {
        let discussion: ReviewDiscussion
        @Binding var filter: Filter
        @Environment(\.reviewStyle) private var style

        var body: some View {
            VStack(alignment: .leading, spacing: style.conversation.detailSpacing) {
                let count = discussion.threads.count { !$0.resolved }
                let summary = Text("\(count) open across all pages and versions")
                    .font(style.conversation.label)
                let picker = Picker("Filter threads", selection: $filter) {
                    ForEach(Filter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.menu).labelsHidden()
                .font(style.conversation.action)
                ViewThatFits(in: .horizontal) {
                    HStack { summary; Spacer(minLength: 0); picker }
                    VStack(alignment: .leading) { summary; picker }
                }
                Text(
                    "Only the owner can resolve a thread. Open threads block sign-off and completion.",
                )
                .font(ReviewFont.caption).foregroundStyle(.secondary)
            }
        }
    }
}

struct PlanDiscussionSearch: View {
    @Binding var query: String
    let prompt: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(spacing: style.conversation.spacing) {
            Image(systemSymbol: .magnifyingglass).foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(prompt, text: $query)
                .textInputAutocapitalization(.never).autocorrectionDisabled()
                .textFieldStyle(.plain).submitLabel(.search)
            if !query.isEmpty {
                Button("Clear search", systemSymbol: .xmarkCircleFill) { query = "" }
                    .buttonStyle(.borderless).labelStyle(.iconOnly).tint(.secondary)
            }
        }
        .font(ReviewFont.callout)
        .padding(.horizontal, style.conversation.surfaceInset)
        .frame(minHeight: style.conversation.target)
        .background(style.deck.soft, in: RoundedRectangle(cornerRadius: style.conversation.radius))
        .listRowSeparator(.hidden)
        .listRowBackground(Color.clear)
    }
}

private struct PlanThreadSummary: View {
    let thread: ReviewThread
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.conversation.spacing) {
            if let first = thread.events.first {
                DiscussionByline(
                    author: first.actor.label,
                    role: first.actor.bylineRole,
                    timestamp: first.timestamp,
                    state: thread.resolved ? "Resolved" : "Open",
                )
                PlanMessagePreview(bodyText: first.body)
            } else {
                Text(verbatim: thread.label)
            }
            ThreadLocation(thread: thread)
        }
        .padding(.vertical, style.conversation.detailSpacing)
        .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

struct PlanMessagePreview: View {
    let bodyText: String

    var body: some View {
        // The whole row opens the thread. Link destinations belong in the detail view.
        let preview = inlineMarkdown(String(bodyText.prefix(256))).labelingEmptyImages
        Text(verbatim: String(preview.characters))
            .font(ReviewFont.body)
            .foregroundStyle(.primary)
            .lineLimit(3)
    }
}

private struct ThreadLocation: View {
    let thread: ReviewThread

    var body: some View {
        Label(thread.anchor.page, systemSymbol: .doc)
            .font(ReviewFont.caption).foregroundStyle(.secondary)
        if thread.placement == nil {
            Label("Needs placement in this version", systemSymbol: .exclamationmarkTriangle)
                .font(ReviewFont.caption)
        }
    }
}
