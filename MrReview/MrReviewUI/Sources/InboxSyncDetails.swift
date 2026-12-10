import SwiftUI

struct InboxSyncDetails: View {
    let status: InboxStatus
    let retry: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    InboxSyncLabel(status: status)
                    if let date = status.checked, status.phase != .checked {
                        Text("Last inbox check \(date.formatted())")
                    }
                    if status.phase == .updateRequired {
                        ReviewUpdateButton()
                    }
                    Button("Refresh") {
                        dismiss()
                        retry()
                    }
                }
                if !status.issues.isEmpty {
                    Section("Issues") {
                        ForEach(status.issues, id: \.self) { issue in
                            Text(verbatim: issue)
                        }
                    }
                }
            }
            .navigationTitle("Review Sync")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
