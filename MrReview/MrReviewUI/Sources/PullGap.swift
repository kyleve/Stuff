import MrReviewAPI
import SFSafeSymbols
import SwiftUI

/// Expanded rows keep the same disclosure and identity. Revealing a span
/// leaves the reader at its first source coordinate in either layout.
struct PullGap: View {
    let reader: PullReader
    let row: PullRow
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    disclosure
                    reason
                    rule
                    Spacer()
                    marks
                }
                VStack(alignment: .leading) {
                    disclosure
                    HStack { reason; rule }
                    marks
                }
            }
            if row.hiddenCritical > 0 {
                Label(
                    "\(row.hiddenCritical) critical edits outside focus",
                    systemSymbol: .exclamationmarkTriangle,
                )
            }
        }
        .font(ReviewFont.subheadline)
        .padding(.horizontal, style.diff.margin)
        .padding(.vertical, style.diff.lineInset)
    }

    private var disclosure: some View {
        let folded = row.omitted > 0
        let count = row.disclosureLines
        let subject = count > 0 ? "\(count) \(count == 1 ? "line" : "lines")" : "context"
        return Button(
            "\(folded ? "Show" : "Hide") \(subject)",
            systemSymbol: folded ? .chevronForward : .chevronDown,
        ) {
            if folded {
                reader.reveal(row)
            } else {
                reader.fold(row)
            }
        }.diffPill()
    }

    @ViewBuilder private var marks: some View {
        if row.omitted > 0, let code = reader.code {
            CodeMarks(code: code, marks: code.marks(in: row))
        }
    }

    private var reason: some View {
        Text(verbatim: explanation).foregroundStyle(.secondary)
    }

    private var explanation: String {
        let reason = row.omission?.capitalized ?? ""
        guard row.omission == "unimportant",
              let rules = reader.classification(row.file) else { return reason }
        let decision = row.coordinate.decision(rules)
        if decision.override != nil {
            return "Temporary file override"
        }
        let match = decision.new.last ?? decision.old.last
        return match?.reason ?? match?.name ?? reason
    }

    @ViewBuilder private var rule: some View {
        if reader.classification(row.file) != nil {
            Button("Why this rule?", systemSymbol: .infoCircle) {
                reader.explaining = row.coordinate
            }
            .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
            .help("Why this rule?")
        }
    }
}

extension View {
    func diffPill() -> some View {
        buttonStyle(DiffPillStyle())
    }
}

private struct DiffPillStyle: ButtonStyle {
    @Environment(\.reviewStyle) private var style
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(ReviewFont.subheadline.weight(.medium))
            .foregroundStyle(enabled ? style.sidebar.link : style.deck.muted)
            .padding(.horizontal, style.diff.pillInset)
            .padding(.vertical, style.diff.pillGap)
            .background(
                configuration.isPressed ? style.strip.current : style.deck.soft,
                in: Capsule(),
            )
            .contentShape(.capsule)
    }
}
