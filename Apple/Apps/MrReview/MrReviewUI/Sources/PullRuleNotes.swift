import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullRuleNotes: View {
    let reader: PullReader
    let file: PullFile

    var body: some View {
        let classification = reader.classification(file.id)
        if reader.isSettings(file.id) || classification?.settings == true {
            Label("Review settings · Always visible", systemSymbol: .gearshape)
        }
        if let result = reader.section(file.id)?.decision, let classification {
            PullLevelNote(reader: reader, file: file, result: result)
            if let suspended = result.suspended {
                Text("Override paused · \(suspended)")
            }
            ForEach(classification.warnings, id: \.self) { Text(verbatim: $0) }
        } else if reader.usingRules, let issue = reader.section(file.id)?.ruleFailure {
            Text("Showing the full file. \(issue)")
            Button("Retry rules") { Task { await reader.readRules(file.id, force: true) } }
        }
    }
}

private struct PullLevelNote: View {
    let reader: PullReader
    let file: PullFile
    let result: PullRuleResult
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let rules = result.classification
        let count = result.highlightCount(result.override)
        if reader.isHidden(file.id), count > 0 {
            Label("\(count) critical items folded", systemSymbol: .exclamationmarkTriangle)
        } else if rules.level == .critical {
            Label { Text("Critical") } icon: { FileCriticalMark() }
                .foregroundStyle(style.files.critical)
        }
        if let level = result.override {
            Text("\(level.rawValue.capitalized) · This PR").foregroundStyle(.secondary)
        } else if rules.level == .unimportant, reader.isHidden(file.id) {
            Text(rules.foldReason ?? "Unimportant").foregroundStyle(.secondary)
        }
    }
}
