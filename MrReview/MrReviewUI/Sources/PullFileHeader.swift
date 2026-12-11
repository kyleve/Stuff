import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFileHeader: View {
    let reader: PullReader
    let file: PullFile
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    title
                    Spacer()
                    controls
                }
                VStack(alignment: .leading) {
                    title
                    controls
                }
            }
            PullFileNotes(reader: reader, file: file)
                .font(ReviewFont.subheadline)
            Divider()
        }
        .padding(.horizontal, style.diff.margin)
        .padding(.top, style.diff.fileSpacing)
    }

    @ViewBuilder private var title: some View {
        if reader.canFold(file.id) {
            let hidden = reader.isHidden(file.id)
            Button { reader.toggleFile(file.id) } label: {
                Label {
                    Text(verbatim: file.path).multilineTextAlignment(.leading)
                } icon: {
                    Image(systemSymbol: hidden ? .chevronForward : .chevronDown)
                        .font(ReviewFont.subheadline).foregroundStyle(.secondary)
                }
                .font(ReviewFont.headline)
            }
            .buttonStyle(.plain)
            .accessibilityValue(hidden ? "Collapsed" : "Expanded")
            .accessibilityHint(hidden ? "Show file" : "Hide file")
        } else {
            Text(verbatim: file.path).font(ReviewFont.headline).textSelection(.enabled)
        }
    }

    private var controls: some View {
        HStack(spacing: style.diff.margin) {
            if reader.section(file.id)?.prose != nil {
                Button(reader.showsProse(file.id) ? "Show source" : "Show formatted") {
                    reader.toggleSource(file.id)
                }
                .diffPill()
            }
            if let browser = reader.viewers {
                FileViewerButton(browser: browser, file: file)
            }
            PullEditCounts(file: file)
            if let code = reader.code {
                CodeMarks(code: code, marks: code.marks[file.id] ?? [])
            }
            ShareLink("Share file", item: reader.destination(file.id).url)
                .labelStyle(.iconOnly)
            PullRuleControls(reader: reader, file: file)
        }
        .buttonStyle(.plain)
    }
}

private struct PullEditCounts: View {
    let file: PullFile
    @Environment(\.reviewStyle) private var style
    var body: some View {
        HStack {
            if let added = file.additions {
                Text("+\(added)").foregroundStyle(style.diff.plus)
                    .accessibilityLabel("\(added) additions")
            }
            if let removed = file.deletions {
                Text("−\(removed)").foregroundStyle(style.diff.minus)
                    .accessibilityLabel("\(removed) deletions")
            }
        }
        .font(ReviewFont.subheadline.monospacedDigit())
    }
}
