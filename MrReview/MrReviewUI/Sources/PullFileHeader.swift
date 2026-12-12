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
            if reader.canRead(file), !reader.isHidden(file.id) {
                PullModePicker(reader: reader, file: file)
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
                    Text(verbatim: reader.displayPath(file)).multilineTextAlignment(.leading)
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
            Text(verbatim: reader.displayPath(file)).font(ReviewFont.headline)
                .textSelection(.enabled)
        }
    }

    private var controls: some View {
        HStack(spacing: style.diff.margin) {
            PullFileActivity(reader: reader, file: file)
            if !reader.canRead(file), reader.section(file.id)?.prose != nil {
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

private struct PullModePicker: View {
    @Bindable var reader: PullReader
    let file: PullFile

    var body: some View {
        Picker("Document view", selection: $reader[modeFor: file.id]) {
            if reader.previewsSVG(file) {
                Text("Preview").tag(PullReadingMode.read)
                Text("Source").tag(PullReadingMode.changes)
            } else {
                ForEach(PullReadingMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
        }
        .pickerStyle(.segmented)
        .controlSize(.small)
        .fixedSize(horizontal: true, vertical: false)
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
