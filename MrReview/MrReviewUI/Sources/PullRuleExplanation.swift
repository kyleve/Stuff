import MrReviewAPI
import SwiftUI
import UIKit

struct PullRuleExplanation: View {
    let reader: PullReader
    let target: PullRuleTarget
    var nested = false
    @Environment(\.dismiss) private var dismiss
    @State private var request = ""
    @State private var copied = false

    var body: some View {
        if nested {
            form
        } else {
            NavigationStack { form }
        }
    }

    private var form: some View {
        Form {
            if let result = reader.section(target.file)?.decision,
               let index = reader.indices[target.file]
            {
                let decision = target.decision(result.classification)
                Section("Applied rules") {
                    Text(verbatim: reader.review.diff.files[index].path)
                    Text("Base settings · \(result.tree)").textSelection(.enabled)
                    if target.line == nil {
                        Text("Whole file · \(result.classification.level.rawValue)")
                        Text("Path alone · \(decision.inherited.rawValue)")
                    } else {
                        Text("Inherited · \(decision.inherited.rawValue)")
                    }
                    Text("Override version · \(result.version.uuidString)").font(ReviewFont.caption)
                        .textSelection(.enabled)
                    if let level = decision.override {
                        Text("This PR · \(level.rawValue)")
                    }
                    if target
                        .line != nil
                    {
                        Text("Presentation · \(decision.presentation.rawValue)")
                    }
                    if let reason = decision.reveal {
                        Text(verbatim: reason)
                    }
                }
                if target.line == nil, !result.classification.examples.isEmpty {
                    Section("Rules on changed lines") {
                        ForEach(result.classification.examples, id: \.self) { range in
                            let example = PullRuleTarget(
                                file: target.file,
                                side: range.side,
                                line: range.lines.lowerBound,
                            )
                            NavigationLink {
                                PullRuleExplanation(reader: reader, target: example, nested: true)
                            } label: {
                                let winner = range.decision.new.last ?? range.decision.old.last
                                VStack(alignment: .leading) {
                                    Text(
                                        "\(range.side == .old ? "Before" : "After") line \(range.lines.lowerBound) · \(range.decision.presentation.rawValue)",
                                    )
                                    if let winner {
                                        Text(verbatim: winner.reason ?? winner.name)
                                    }
                                }
                            }
                        }
                    }
                }
                matches("Before", decision.old, decision.oldLevel)
                matches("After", decision.new, decision.newLevel)
                Section("Ask an agent to change repository rules") {
                    TextField("Describe what should change", text: $request, axis: .vertical)
                    let text = target.request(
                        request,
                        review: reader.review,
                        file: reader.review.diff.files[index],
                        result: result,
                    )
                    Text(verbatim: text).textSelection(.enabled)
                    Button(copied ? "Copied" : "Copy request") {
                        UIPasteboard.general.string = text
                        copied = true
                    }.disabled(request.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Text("Paste into your agent when ready. Copying sends nothing.")
                }
            } else {
                Text("The rules changed. Reopen this example.")
            }
        }
        .onChange(of: request) { copied = false }
        .navigationTitle("Why this rule?")
        .toolbar {
            if !nested {
                Button("Done") { dismiss() }
            }
        }
    }

    @ViewBuilder private func matches(
        _ title: String,
        _ values: [PullRuleMatch],
        _ level: PullCriticality?,
    ) -> some View {
        if let level {
            Section(title + " · " + level.rawValue) {
                if values.isEmpty {
                    Text("Repository default")
                }
                ForEach(values.indices, id: \.self) { i in
                    let match = values[i]
                    VStack(alignment: .leading) {
                        Text(verbatim: match.name + " · " + match.level
                            .rawValue + (i == values.count - 1 ? " · Winner" : ""))
                        Text(verbatim: match.path + " line " + String(match.line))
                            .font(ReviewFont.caption)
                        if let reason = match.reason {
                            Text(verbatim: reason)
                        }
                    }
                }
            }
        }
    }
}

extension PullRuleTarget {
    func request(
        _ change: String,
        review: PullReview,
        file: PullFile,
        result: PullRuleResult,
    ) -> String {
        let decision = decision(result.classification)
        let examples = line == nil ? result.classification.examples.map(\.decision) : []
        let matches = ([decision] + examples).flatMap { $0.old + $0.new }
            .map { "\($0.path) line \($0.line) · \($0.name)" }
        let lines = line.map { $0 ... $0 }
        let knownSide = side ?? (file.new == nil ? .old : .new)
        let link = PullDestination(
            id: review.metadata.summary.id,
            registration: review.repository.registration,
            comparison: review.diff.id,
            fileID: file.id,
            side: line == nil ? nil : knownSide,
            lines: lines,
        )
        let location = (file[knownSide]?.path ?? file.path) + " · " + knownSide
            .rawValue + (line.map { " line \($0)" } ?? "")
        return [
            change,
            "Propose a repository rule change and show examples that match and stay visible.",
            review.metadata.summary.id.url.absoluteString,
            "Comparison \(review.diff.id) · Base \(review.diff.base) · Head \(review.diff.head)",
            location,
            "Settings \(result.tree)",
            matches.isEmpty ? "Default rule" : matches.joined(separator: "\n"),
            link.url.absoluteString,
        ].joined(separator: "\n")
    }
}
