import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFileList: View {
    let reader: PullReader
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List(reader.review.diff.files
                .filter {
                    query.isEmpty || $0.path.localizedCaseInsensitiveContains(query) || $0.old?.path
                        .localizedCaseInsensitiveContains(query) == true
                }) { file in
                    Button {
                        reader.filesOpen = false
                        reader.go(reader.destination(file.id))
                    } label: {
                        VStack(alignment: .leading) {
                            Text(verbatim: file.path)
                            if let old = file.old?.path, old != file.path {
                                Text("From \(old)")
                            }
                            if let result = reader.classification(file.id) {
                                Text(result.settings ? "Review settings" : result.level.rawValue
                                    .capitalized)
                                    .font(.subheadline.bold())
                            } else if reader.ruleFailures[file.id] != nil {
                                Text("Rules unavailable")
                            }
                        }
                    }
                    .task(id: reader.usingRules) { await reader.readRules(file.id) }
                }
                .searchable(text: $query, prompt: "Find a changed file")
                .navigationTitle("Changed files")
                .toolbar { Button("Done") { dismiss() } }
        }
    }
}

struct PullFileHeader: View {
    @Environment(\.progressCommands) private var commands
    @Environment(\.reviewProgress) private var progress
    let reader: PullReader
    let file: PullFile
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading) {
            Text(verbatim: file.path).font(.headline.monospaced()).textSelection(.enabled)
            if file.old?.mode == "160000" || file.new?.mode == "160000" {
                Text([file.old?.oid, file.new?.oid].compactMap(\.self).joined(separator: " → "))
                    .textSelection(.enabled)
            }
            if let old = file.old, old.path != file.path {
                Text("From \(old.path)")
            }
            Text(detail).font(.subheadline.monospacedDigit())
            ForEach(
                (reader.focus[file.id] ?? []).filter { $0.issue == nil && $0.lines == nil },
                id: \.self,
            ) { mark in
                Label(mark.reason, systemSymbol: .scope).padding(style.mark.inset)
                    .background(style.mark.fill)
            }
            if reader.isSettings(file.id), reader.classification(file.id)?.settings != true {
                Label("Review settings · Always visible", systemSymbol: .gearshape)
            }
            if let commands, let item = progress?.files.first(where: { $0.id == file.id }) {
                Menu(item.statusLabel) { commands.actions(item) }
                    .accessibilityLabel("File progress · " + item.statusLabel)
                if let message = item.issue ?? item.reason {
                    Text(verbatim: message).font(.subheadline)
                }
            }
            PullRuleControls(reader: reader, file: file)
            if reader.classification(file.id)?.level == .skim, !reader.expanded.contains(file.id),
               !reader.showEverything
            {
                Button("Expand skim preview") { reader.reveal(file.id) }
            }
            if let code = reader.code {
                CodeFileActions(reader: reader, code: code, file: file)
            }
            ShareLink("Share file", item: reader.destination(file.id).url).font(.subheadline)
        }
        .padding(style.diff.margin)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.reader.codeFill)
        .padding(.top, style.diff.margin)
    }

    private var detail: String {
        let names = [
            "M": "Modified",
            "A": "Added",
            "D": "Deleted",
            "R": "Renamed",
            "C": "Copied",
            "T": "Type changed",
        ]
        var values = [names[file.status] ?? file.status]
        if let added = file.additions {
            values.append("+\(added)")
        }
        if let removed = file.deletions {
            values.append("−\(removed)")
        }
        if file.old?.mode != file.new?.mode {
            values
                .append([file.old?.mode, file.new?.mode].compactMap(\.self)
                    .joined(separator: " → "))
        }
        return values.joined(separator: " · ")
    }
}

struct PullPatchStatus: View {
    let reader: PullReader
    let file: PullFile

    var body: some View {
        VStack(alignment: .leading) {
            if let problem = reader.errors[file.id] ?? reader.patches[file.id]?.issue {
                Text(verbatim: problem)
                if let url = reader.source(file, side: .old) {
                    Link(
                        "Before on GitHub",
                        destination: url,
                    )
                }
                if let url = reader.source(file, side: .new) {
                    Link(
                        "After on GitHub",
                        destination: url,
                    )
                }
                Button("Retry") { reader.retry(file.id) }
            } else if reader.patches[file.id] == nil {
                ProgressView("Loading changes").frame(minHeight: 100)
            } else if reader.projections[file.id]?.rows.isEmpty == true {
                Text("No text edits in this file.")
            }
            if let reasons = reader.projections[file.id]?.missing, !reasons.isEmpty {
                Text("Focus outside loaded context").bold()
                Text(verbatim: reasons.joined(separator: "\n"))
            }
            if reader.patches[file.id] != nil {
                Button("Load more context") { reader.retry(file.id, more: true) }
                    .disabled((reader.contexts[file.id] ?? 3) >= 100_000)
            }
        }.padding().font(.callout)
    }
}
