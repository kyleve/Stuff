import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullRuleControls: View {
    let reader: PullReader
    let file: PullFile
    @State private var pending: Override?

    struct Override {
        let level: PullCriticality?
        let version: UUID
        let count: Int
    }

    var body: some View {
        if reader.usingRules {
            if let result = reader.decisions[file.id] {
                let rules = result.classification
                if rules.settings {
                    Label("Review settings · Always visible", systemSymbol: .gearshape)
                }
                Menu {
                    Button("Why this rule?") { reader.explaining = .init(file: file.id) }
                    if !rules.settings {
                        Section("Only this PR") {
                            ForEach(PullCriticality.allCases.reversed(), id: \.self) { level in
                                Button(level.rawValue.capitalized) {
                                    select(level, result)
                                }
                            }
                            Button("Reset to repository rules") { select(nil, result) }
                                .disabled(result.override == nil && result.suspended == nil)
                        }
                    }
                } label: {
                    let label = result.override.map { $0.rawValue.capitalized + " · This PR" }
                        ?? rules.level.rawValue.capitalized
                    Label(
                        label,
                        systemSymbol: rules
                            .level == .critical ? .exclamationmarkTriangle : .chevronDown,
                    )
                }
                .disabled(reader.saving.contains(file.id))
                .confirmationDialog("Change this file for this PR?", isPresented: Binding(
                    get: { pending != nil },
                    set: {
                        if !$0 {
                            pending = nil
                        }
                    },
                ), presenting: pending) { choice in
                    Button("Apply to this file") { save(choice) }
                } message: { choice in
                    Text(
                        "\(choice.count) critical items will lose their highlight. Repository rules stay unchanged.",
                    )
                }
                if let suspended = result.suspended {
                    Text("Override paused · \(suspended)")
                }
                ForEach(rules.warnings, id: \.self) { Text(verbatim: $0) }
                if reader.only, !reader.showEverything, reader.isHidden(file.id),
                   result.highlightCount(result.override) > 0
                {
                    Text("\(result.highlightCount(result.override)) critical items outside focus")
                }
            } else if let issue = reader.ruleFailures[file.id] {
                Text("Showing the full file. \(issue)")
                Button("Retry rules") { Task { await reader.readRules(file.id, force: true) } }
            }
        }
    }

    private func select(_ level: PullCriticality?, _ result: PullRuleResult) {
        let lost = max(0, result.highlightCount(result.override) - result.highlightCount(level))
        let choice = Override(level: level, version: result.version, count: lost)
        if lost > 0 {
            pending = choice
        } else {
            save(choice)
        }
    }

    private func save(_ choice: Override) {
        Task { await reader.saveLevel(choice.level, file: file.id, expected: choice.version) }
    }
}

struct PullGap: View {
    let reader: PullReader
    let file: PullFile
    let row: PullRow?

    var body: some View {
        VStack(alignment: .leading) {
            if let row {
                let count = row.omission == "unimportant" ? row.hiddenEdits : row.omitted
                Button(
                    "Show \(count) \(count == 1 ? "line" : "lines") · \(row.omission ?? "hidden")",
                ) {
                    reader.reveal(row)
                }
                if row
                    .hiddenCritical >
                    0
                {
                    Text("\(row.hiddenCritical) critical edits outside focus")
                }
                explanation(row.coordinate)
            } else {
                if let rules = reader.classification(file.id), rules.level == .unimportant {
                    Text("Unimportant · \(rules.changedCount) changed lines")
                    explanation(.init(file: file.id))
                }
                Button("Show full file") { reader.reveal(file.id) }
            }
        }.padding()
    }

    @ViewBuilder private func explanation(_ target: PullRuleTarget) -> some View {
        if let rules = reader.classification(file.id) {
            let decision = target.decision(rules)
            if decision.override != nil {
                Text("Temporary file override")
            } else if target.line == nil, let reason = rules.foldReason {
                Text(verbatim: reason)
            } else if let match = decision.new.last ?? decision.old.last {
                Text(verbatim: match.reason ?? match.name)
            }
            Button("Why this rule?") { reader.explaining = target }
        }
    }
}

extension PullRuleResult {
    func highlightCount(_ level: PullCriticality?) -> Int {
        guard let level else { return classification.criticalCount }
        return level == .critical ? max(1, classification.changedCount) : 0
    }
}
