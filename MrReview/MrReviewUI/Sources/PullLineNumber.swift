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

    var body: some View {
        Button { showing = true } label: {
            Text(verbatim: reader.section(file)?.lineNumberSample ?? String(value))
                .hidden()
                .fixedSize()
                .frame(
                    minWidth: style.diff.minimumGutterWidth,
                    minHeight: style.diff.lineNumberTargetHeight,
                    alignment: .trailing,
                )
                .overlay(alignment: .trailing) { Text(verbatim: String(value)).fixedSize() }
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
