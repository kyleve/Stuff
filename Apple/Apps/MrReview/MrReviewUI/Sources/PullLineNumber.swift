import MrReviewAPI
import SwiftUI

/// Keep only the number in the diff. SwiftUI creates the action controls for
/// the selected gutter after a click, tap or keyboard activation.
struct PullLineNumber: View {
    let reader: PullReader
    let file: String
    let side: PullSide
    let value: Int
    let previous: Int?
    var paragraph: [PullLine] = []
    @Environment(\.reviewStyle) private var style
    @State private var showing = false

    /// A figure space has the same advance as a tabular digit. A single
    /// label sizes the gutter even when the widest number is offscreen.
    private var number: String {
        let digits = String(value)
        let width = reader.section(file)?.lineNumberSample.count ?? digits.count
        if let last = paragraph.last, let end = side == .old ? last.old : last.new {
            // Two two-digit numbers and the dash fit the normal gutter.
            // Stack longer ranges so they do not push prose over to the right.
            return width <= 2 ? "\(value)–\(end)" : "\(value)–\n\(end)"
        }
        return String(repeating: "\u{2007}", count: max(0, width - digits.count)) + digits
    }

    var body: some View {
        Button { showing = true } label: {
            Text(verbatim: number)
                .multilineTextAlignment(.trailing)
                .fixedSize()
                .frame(
                    minWidth: style.diff.minimumGutterWidth,
                    minHeight: style.diff.lineNumberTargetHeight,
                    alignment: .trailing,
                )
                .font(style.diff.lineLabel.monospacedDigit())
                .foregroundStyle(style.deck.muted)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(paragraph.isEmpty
            ? Text("\(side == .old ? "Before" : "After") line \(value)")
            :
            Text(
                "\(side == .old ? "Before" : "After") lines \(value) through \(value + paragraph.count - 1)",
            ))
        .accessibilityHint("Show line actions")
        .popover(isPresented: $showing) {
            PullLineActions(
                reader: reader,
                file: file,
                side: side,
                line: value,
                previous: previous,
                paragraph: paragraph,
            )
            .id(paragraph)
        }
    }
}
