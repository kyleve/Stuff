import SFSafeSymbols
import SwiftUI

struct InboxSyncDetails: View {
    let status: InboxStatus
    let retry: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var statusSymbol: SFSymbol {
        switch status.phase {
            case .loading, .refreshing: .arrowClockwise
            case .checked: .checkmark
            case .incomplete, .interrupted, .updateRequired: .exclamationmarkTriangle
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Label { status.title } icon: {
                        Image(systemSymbol: statusSymbol)
                    }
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
