import MrReviewAPI
import SwiftUI

struct PullRulePreviewView: View {
    let reader: PullReader
    @Environment(\.dismiss) private var dismiss
    @State private var value: PullRulePreview?
    @State private var failure: String?
    @State private var attempt = UUID()

    var body: some View {
        NavigationStack {
            List {
                Text(
                    "Compare base \(reader.review.diff.base.prefix(8)) with proposed settings on \(reader.review.diff.head.prefix(8)). Both use this patch with temporary overrides set aside. Your reader stays unchanged.",
                )
                if let browser = reader.viewers {
                    ViewerRuleOptions(browser: browser)
                }
                if let value {
                    if value.incompleteFiles != 0 {
                        Text(
                            "Partial counts · \(value.incompleteFiles) files could not be checked.",
                        )
                    }
                    Text(
                        "\(value.changedFiles) of \(value.fileCount) files affected · \(value.changedLines) lines",
                    )
                    examples("Would change", value.matches)
                    examples("Would stay the same", value.misses)
                    examples("Unavailable", value.unavailable)
                } else if let failure {
                    Text(verbatim: failure)
                    Button("Retry") { attempt = UUID() }
                } else {
                    ProgressView("Checking proposed settings")
                }
            }
            .navigationTitle("Preview head rules")
            .toolbar { Button("Done") { dismiss() } }
            .task(id: attempt) {
                failure = nil
                do {
                    let result = try await reader.rules?.preview()
                    if !Task.isCancelled {
                        value = result
                    }
                } catch {
                    if !Task.isCancelled {
                        failure = explanation(error)
                    }
                }
            }
        }
    }

    @ViewBuilder private func examples(
        _ title: String,
        _ examples: [PullRulePreview.Example],
    ) -> some View {
        if !examples.isEmpty {
            Section(title) {
                ForEach(examples, id: \.fileID) { item in
                    VStack(alignment: .leading) {
                        Text(verbatim: item.path)
                        Text(
                            "\(item.base.rawValue) → \(item.proposed.rawValue) · \(item.changedLines) lines",
                        )
                        ForEach(item.warnings, id: \.self) { Text(verbatim: $0) }
                    }
                }
            }
        }
    }
}
