import MrReviewAPI
import SwiftUI

/// The full patch, partial preview and retained comparison share change colors and spoken status.
struct PullChangeLine<Gutter: View>: View {
    let line: PullLine
    let side: PullSide
    var continuation: [PullLine] = []
    var tintCell = true
    let prose: PullProse?
    var runs: [SyntaxRun] = []
    @ViewBuilder let gutter: () -> Gutter
    @Environment(\.reviewStyle) private var style

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: style.diff.columnSpacing) {
            gutter()
            if style.diff.showChangeMarkers {
                Text(verbatim: line.kind.changeMarker)
                    .foregroundStyle(line.kind == .addition ? style.diff.plus : style.diff.minus)
                    .accessibilityHidden(true)
            }
            PullLineText(
                line: line,
                side: side,
                prose: prose,
                continuation: continuation,
                runs: runs,
            )
            .accessibilityValue(Text(verbatim: line.kind.changeDescription))
        }
        .font(style.reader.code)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, style.diff.lineInset)
        .background(tintCell ? line.kind.fill(style.diff) : Color.clear)
    }
}

extension PullLine.Kind {
    func fill(_ diff: MrReviewStylesheet.Diff) -> Color {
        switch self {
            case .addition: diff.added
            case .deletion: diff.removed
            case .context, .header, .note: .clear
        }
    }

    fileprivate var changeMarker: String {
        switch self {
            case .addition: "+"
            case .deletion: "−"
            case .context, .header, .note: " "
        }
    }

    fileprivate var changeDescription: String {
        switch self {
            case .addition: "Added"
            case .deletion: "Removed"
            case .context, .header, .note: ""
        }
    }
}
