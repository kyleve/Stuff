import MrReviewAPI
import SwiftUI

struct GuidanceList: View {
    let reader: DiscussionReader
    @State private var filter = GuidanceFilter()
    @State private var query = ""
    @State private var history = false

    private var pages: [ReviewDocument] {
        reader.display?.reader.content.pages ?? []
    }

    var body: some View {
        List {
            PlanDiscussionSearch(query: $query, prompt: "Find guidance")
            if reader.summary != nil {
                Button("Add guidance") {
                    reader.compose(DiscussionDraft(purpose: .guidance(
                        editing: nil,
                        promotedFrom: nil,
                    )))
                }
            }
            if let discussion = reader.discussion {
                let authors = Set(discussion.guidance.flatMap(\.events).map(\.actor.label)).sorted()
                DisclosureGroup("Filter guidance") {
                    GuidanceFilters(filter: $filter, pages: pages, authors: authors)
                }
                if reader.display?.revision != nil || reader.earlier != nil {
                    Toggle("Compare guidance then and now", isOn: $history)
                }
                if history {
                    if reader.earlier != nil {
                        GuidanceHistory(
                            notes: reader.earlier?.earlierGuidance,
                            title: "At the earlier revision",
                            current: discussion.guidance,
                        )
                    }
                    if reader.display?.revision != nil {
                        GuidanceHistory(
                            notes: discussion.earlierGuidance,
                            title: "At the selected revision",
                            current: discussion.guidance,
                        )
                    }
                }
                ConversationSection(title: "Current guidance") {
                    ForEach(discussion.guidance.filter(matches)) { note in
                        Button { reader.open(.note(note.id), reveal: true) } label: {
                            GuidanceSummary(note: note)
                        }
                        .buttonStyle(.plain)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    }
                    if !discussion.guidance
                        .contains(where: matches)
                    {
                        Text("No matching guidance.")
                    }
                }
            }
        }
        .conversationList()
        .pickerStyle(.menu)
    }

    private func matches(_ note: GuidanceNote) -> Bool {
        reader.choices?.contains(.note(note.id)) != false && filter.matches(note)
            &&
            (query.isEmpty || note.events
                .contains { $0.body.localizedCaseInsensitiveContains(query) })
    }
}

struct GuidanceSummary: View {
    let note: GuidanceNote
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.conversation.detailSpacing) {
            PlanMessagePreview(bodyText: (note.proposal ?? note.effective ?? note.latestWording)?
                .body ?? note.label)
            GuidanceState(note: note)
        }
        .font(ReviewFont.caption).foregroundStyle(.secondary)
        .padding(.vertical, style.conversation.detailSpacing)
        .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
        .accessibilityElement(children: .combine)
    }
}

private struct GuidanceState: View {
    let note: GuidanceNote

    var body: some View {
        if let proposal = note.proposal {
            Text("Proposed · " + (proposal.guidance?.scope.label ?? ""))
        }
        if let active = note.effective {
            Text("In force · " + (active.guidance?.scope.label ?? ""))
            if note.proposal != nil {
                Text(verbatim: active.body).font(ReviewFont.body).foregroundStyle(.primary)
            }
        }
        if note.effective == nil, note.proposal == nil {
            Text("Inactive")
        }
        if note.anchor != nil, note.placement == nil {
            Text("Needs placement in this version")
        }
    }
}

private struct GuidanceHistory: View {
    let notes: [GuidanceNote]?
    let title: String
    let current: [GuidanceNote]

    var body: some View {
        ConversationSection(title: title) {
            if let notes {
                if notes.isEmpty {
                    Text("No notes recorded.")
                }
                ForEach(notes) { note in
                    HistoricalGuidance(
                        note: note,
                        unchanged: current.first { $0.id == note.id }?.latest == note.latest,
                    )
                }
                ForEach(current.filter { item in
                    !notes.contains { $0.id == item.id }
                }) { Text("Added since · " + $0.label) }
            } else {
                Text("This revision has no guidance record.")
            }
        }
    }
}

private struct HistoricalGuidance: View {
    let note: GuidanceNote
    let unchanged: Bool

    var body: some View {
        Text(unchanged ? "Unchanged" : "Changed since")
        if let effective = note.effective {
            EventText(event: effective)
        }
        if let proposal = note.proposal {
            EventText(event: proposal)
        }
    }
}
