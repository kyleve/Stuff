import MrReviewAPI
import MrReviewCore
import SFSafeSymbols
import SwiftUI

struct DiscussionPanel: View {
    @Bindable var reader: DiscussionReader

    var body: some View {
        NavigationStack {
            Group {
                if let editor = reader.composer, reader.canWrite {
                    DiscussionForm(reader: reader, editor: editor)
                        .id(ObjectIdentifier(editor))
                } else if let item = reader.selected {
                    DiscussionDetail(reader: reader, item: item)
                        .id(item)
                } else {
                    lists
                }
            }
            .safeAreaInset(edge: .top) { DiscussionStatus(reader: reader) }
            .toolbar {
                if reader.composer != nil || reader.selected != nil {
                    ToolbarItem(placement: .navigation) {
                        Button("Back", systemSymbol: .chevronLeft) {
                            if reader.composer != nil {
                                reader.closeEditor()
                            } else {
                                reader.selected = nil
                            }
                        }
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { reader.presented = false }
                }
            }
        }
    }

    private var lists: some View {
        Group {
            switch reader.list {
                case .discussions: ThreadList(reader: reader)
                case .guidance: GuidanceList(reader: reader)
                case .batch: BatchList(reader: reader)
                case .drafts: DraftList(reader: reader)
                case .clearance: ClearanceView(reader: reader)
            }
        }
        .safeAreaInset(edge: .top) {
            VStack {
                Picker("Review list", selection: $reader.list) {
                    ForEach(DiscussionReader.ListKind.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.menu)
                if reader.choices != nil {
                    Button("Show the whole plan") { reader.choices = nil }
                }
            }
            .background(.background)
        }
        .navigationTitle("Current review")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct DiscussionStatus: View {
    let reader: DiscussionReader

    var body: some View {
        VStack {
            if !reader.canWrite {
                Text("Read only")
            }
            if case .interrupted = reader.session
                .connection
            {
                ConnectionStatus(session: reader.session)
            }
            if let error = reader.loadError ?? reader.error {
                Text((error as? DiscussionError)?.localizedDescription ?? explanation(error))
                Button("Retry") { reader.error = nil; reader.refresh() }
            }
            if let issue = reader.summary?.discussionIssue {
                Text(issue)
            }
            if let issue = reader.discussion?.issues.first {
                Text("Review unknown. " + issue)
            }
            if let notice = reader.notice {
                Text(notice)
            }
        }
        .font(.footnote)
        .frame(maxWidth: .infinity)
        .background(.background)
    }
}
