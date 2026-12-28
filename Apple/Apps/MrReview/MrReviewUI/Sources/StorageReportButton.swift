import MrReviewAPI
import SwiftUI

struct StorageReportButton: View {
    let report: ClientStorageReport
    let destination: URL
    let send: () -> Void
    @State private var preview: Preview?

    /// A refresh behind the sheet must never change the numbers being approved.
    private struct Preview: Identifiable {
        let id = UUID()
        let destination: URL
        let report: ClientStorageReport
        let send: () -> Void
    }

    var body: some View {
        Section {
            Button("Preview Storage Report…") { preview = Preview(
                destination: destination,
                report: report,
                send: send,
            ) }
            .sheet(item: $preview) { value in
                StorageReportPreview(
                    report: value.report,
                    destination: value.destination,
                    send: value.send,
                )
            }
        } footer: {
            Text(
                "Share counts and sizes with your paired Mac. The report includes no review titles, paths or text.",
            )
        }
    }
}

private struct StorageReportPreview: View {
    let report: ClientStorageReport
    let destination: URL
    let send: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("To", value: destination.absoluteString)
                    LabeledContent(
                        "App build",
                        value: report.appBuild.formatted(.number.grouping(.never)),
                    )
                    LabeledContent(
                        "Reader files (bytes)",
                        value: report.storeBytes?.formatted() ?? "Unavailable",
                    )
                    LabeledContent(
                        "Download limit (bytes)",
                        value: report.cacheLimitBytes.formatted(),
                    )
                } footer: {
                    Text(
                        "Your Mac keeps the latest report with this device and the time it arrived. Sending a new report replaces the previous one.",
                    )
                }
                Section("Records · Bytes") {
                    StorageCategories(report: report, format: .exact)
                    LabeledContent(
                        "Kept data",
                        value: StorageCategories.Format.exact.value(report.retained),
                    )
                }
            }
            .navigationTitle("Storage Report")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send Report") {
                        send()
                        dismiss()
                    }
                }
            }
        }
    }
}
