import SwiftUI

struct PullDocumentStatus: View {
    let reader: PullReader
    let section: PullFileSection
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.reader.spacing) {
            if let issue = section.documentIssue {
                Text(verbatim: issue)
                HStack {
                    Button("Retry") {
                        section.documentIssue = nil
                        section.documentRequest = UUID()
                    }
                    Button("Show changes") { reader.present(.changes, file: section.id) }
                }
            } else if section.document != nil {
                Text("This document is empty.").foregroundStyle(.secondary)
            } else {
                ProgressView("Loading document")
                    .task(id: section.documentRequest) { await reader.readDocument(section) }
            }
        }
        .padding(style.reader.inset)
        .frame(maxWidth: .infinity, alignment: .center)
        .background(style.reader.paper)
    }
}
