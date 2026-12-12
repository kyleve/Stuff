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
    @Environment(\.reviewStyle) private var style
    @State private var showing = false

    /// A figure space has the same advance as a tabular digit. A single
    /// label sizes the gutter even when the widest number is offscreen.
    private var number: String {
        let digits = String(value)
        let width = reader.section(file)?.lineNumberSample.count ?? digits.count
        return String(repeating: "\u{2007}", count: max(0, width - digits.count)) + digits
    }

    var body: some View {
        Button { showing = true } label: {
            Text(verbatim: number)
                .fixedSize()
                .frame(
                    minWidth: style.diff.minimumGutterWidth,
                    minHeight: style.diff.lineNumberTargetHeight,
                    alignment: .trailing,
                )
                .font(style.diff.lineLabel.monospacedDigit())
                .foregroundStyle(.secondary)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(side == .old ? "Before" : "After") line \(value)")
        .accessibilityHint("Show line actions")
        .popover(isPresented: $showing) {
            PullLineActions(reader: reader, file: file, side: side, line: value, previous: previous)
        }
    }
}
