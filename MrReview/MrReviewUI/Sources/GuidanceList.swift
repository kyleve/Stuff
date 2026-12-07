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
                Section("Current guidance") {
                    ForEach(discussion.guidance.filter(matches)) { note in
                        Button { reader.open(.note(note.id), reveal: true) } label: {
                            GuidanceSummary(note: note)
                        }
                    }
                    if !discussion.guidance
                        .contains(where: matches)
                    {
                        Text("No matching guidance.")
                    }
                }
            }
        }
        .searchable(text: $query, prompt: "Find guidance")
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

    var body: some View {
        VStack(alignment: .leading) {
            Text(note.label)
            if let proposal = note
                .proposal
            {
                Text("Proposed · " + (proposal.guidance?.scope.label ?? ""))
            }
            if let active = note.effective {
                Text("In force · " + (active.guidance?.scope.label ?? ""))
                if note.proposal != nil {
                    Text(active.body)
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
}

private struct GuidanceHistory: View {
    let notes: [GuidanceNote]?
    let title: String
    let current: [GuidanceNote]

    var body: some View {
        Section(title) {
            if let notes {
                if notes.isEmpty {
                    Text("No notes recorded.")
                }
                ForEach(notes) { note in
                    Text(current.first { $0.id == note.id }?.latest == note
                        .latest ? "Unchanged" : "Changed since")
                    if let effective = note.effective {
                        EventText(event: effective)
                    }
                    if let proposal = note.proposal {
                        EventText(event: proposal)
                    }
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
