import MrReviewAPI
import SFSafeSymbols
import SwiftUI

/// Keep the confirmation on the persistent menu button. The selected menu
/// item disappears before the reviewer can confirm a criticality change.
struct PullRuleControls: View {
    let reader: PullReader
    let file: PullFile
    @Environment(\.localProgress) private var localProgress
    @Environment(\.progressCommands) private var commands
    @Environment(\.reviewProgress) private var progress
    @State private var pending: Override?

    struct Override {
        let level: PullCriticality?
        let version: UUID
        let count: Int
    }

    var body: some View {
        Menu {
            actions
        } label: {
            Label("File options", systemSymbol: .ellipsis)
        }
        .labelStyle(.iconOnly)
        .menuIndicator(.hidden)
        .confirmationDialog(
            "Change this file for this PR?",
            isPresented: $pending.isPresent,
            presenting: pending,
        ) { choice in
            Button("Apply to this file") { save(choice) }
        } message: { choice in
            Text(
                "\(choice.count) critical items will lose their highlight. Repository rules stay unchanged.",
            )
        }
    }

    @ViewBuilder private var actions: some View {
        Button("Copy file path") { UIPasteboard.general.string = file.path }
        if let code = reader.code, let anchor = reader.codeAnchor(file) {
            Button("Comment on GitHub · Private draft") { code.edit(anchor) }
            Button("Ask privately") { code.open(.question(anchor, nil)) }
        }
        if let commands, let item = progress?.files.first(where: { $0.id == file.id }) {
            Menu(localProgress?.status(file.id) ?? item.statusLabel) { commands.actions(item) }
        }
        if reader.usingRules, let result = reader.decisions[file.id] {
            PullLevelMenu(
                reader: reader,
                file: file,
                result: result,
                select: { select($0, result) },
            )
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

extension PullRuleControls.Override? {
    fileprivate var isPresent: Bool {
        get { self != nil }
        set {
            if !newValue {
                self = nil
            }
        }
    }
}

private struct PullLevelMenu: View {
    let reader: PullReader
    let file: PullFile
    let result: PullRuleResult
    let select: (PullCriticality?) -> Void

    var body: some View {
        Section("Review level · \(result.classification.level.rawValue.capitalized)") {
            Button("Why this rule?") { reader.explaining = .init(file: file.id) }
            if !result.classification.settings {
                Menu("Change for this PR") {
                    ForEach(PullCriticality.allCases.reversed(), id: \.self) { level in
                        Button(level.rawValue.capitalized) { select(level) }
                    }
                    Button("Reset to repository rules") { select(nil) }
                        .disabled(result.override == nil && result.suspended == nil)
                }
                .disabled(reader.saving.contains(file.id))
            }
            if result.classification.level == .skim, !reader.expanded.contains(file.id),
               !reader.showEverything
            {
                Button("Expand skim preview") { reader.reveal(file.id) }
            }
        }
    }
}

extension PullRuleResult {
    func highlightCount(_ level: PullCriticality?) -> Int {
        guard let level else { return classification.criticalCount }
        return level == .critical ? max(1, classification.changedCount) : 0
    }
}
