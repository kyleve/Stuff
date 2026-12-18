import MrReviewAPI
import SFSafeSymbols
import SwiftUI

struct PullFileHeader: View {
    let reader: PullReader
    let file: PullFile
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.diff.headingGap) {
            ViewThatFits(in: .horizontal) {
                HStack {
                    title
                    Spacer()
                    // Move the actions below the title before splitting a count.
                    controls.fixedSize(horizontal: true, vertical: false)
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
        }
        .padding(.horizontal, style.diff.margin)
        .padding(.vertical, style.diff.fileInset)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.deck.surface)
        .overlay(alignment: .top) { Divider() }
        .overlay(alignment: .bottom) { Divider() }
        .padding(.top, style.diff.fileSpacing)
    }

    @ViewBuilder private var title: some View {
        if reader.canFold(file.id) {
            let hidden = reader.isHidden(file.id)
            Button { reader.toggleFile(file.id) } label: {
                Label {
                    FilePathLabel(path: reader.displayPath(file)).multilineTextAlignment(.leading)
                } icon: {
                    Image(systemSymbol: hidden ? .chevronForward : .chevronDown)
                        .font(ReviewFont.subheadline).foregroundStyle(.secondary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
            .accessibilityValue(hidden ? "Collapsed" : "Expanded")
            .accessibilityHint(hidden ? "Show file" : "Hide file")
        } else {
            FilePathLabel(path: reader.displayPath(file))
                .accessibilityAddTraits(.isHeader)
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

struct FilePathLabel: View {
    let path: String
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if let slash = path.lastIndex(of: "/") {
            let directory = Text(verbatim: String(path[...slash]))
                .font(style.diff.directory).foregroundStyle(style.deck.muted)
            Text("\(directory)\(String(path[path.index(after: slash)...]))")
                .font(style.diff.fileTitle)
        } else {
            Text(verbatim: path).font(style.diff.fileTitle)
        }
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

    var body: some View {
        let counts = PullEditCountLabels(file: file)
        ViewThatFits(in: .horizontal) {
            HStack { counts }.fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .trailing, spacing: 0) { counts }
        }
        .font(ReviewFont.subheadline.monospacedDigit())
    }
}

private struct PullEditCountLabels: View {
    let file: PullFile
    @Environment(\.reviewStyle) private var style

    var body: some View {
        if let added = file.additions {
            Text("+\(added)").foregroundStyle(style.diff.plus)
                .accessibilityLabel("\(added) additions")
        }
        if let removed = file.deletions {
            Text("−\(removed)").foregroundStyle(style.diff.minus)
                .accessibilityLabel("\(removed) deletions")
        }
    }
}
