import MrReviewAPI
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

    var body: some View {
        List {
            if let discussion = reader.discussion {
                Section("All pages and versions") {
                    Text("\(discussion.threads.filter { !$0.resolved }.count) open")
                    Text(
                        "Only the owner can resolve a thread. Open threads block sign-off and completion.",
                    )
                    .font(ReviewFont.footnote)
                    ForEach(discussion.issues.indices, id: \.self) {
                        Text(discussion.issues[$0]).textSelection(.enabled)
                    }
                }
                Picker("Show", selection: $filter) {
                    ForEach(Filter.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                ForEach(threads) { thread in
                    Button {
                        reader.open(.thread(thread.id), reveal: true)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(thread.label)
                            Text(thread.anchor.page).font(ReviewFont.caption)
                            if thread
                                .placement ==
                                nil
                            {
                                Text("Needs placement in this version").font(ReviewFont.caption)
                            }
                        }
                    }
                }
                if threads.isEmpty {
                    Text("No matching discussions.")
                }
                if let choices = reader.choices,
                   choices.contains(where: {
                       if case .note = $0 {
                           true
                       } else {
                           false
                       }
                   })
                {
                    Button("See guidance here") { reader.list = .guidance }
                }
            } else {
                Text("Discussion unavailable. Refresh to check again.")
            }
        }
        .searchable(text: $query, prompt: "Find a message or page")
        .refreshable { await reader.reload() }
    }
}
