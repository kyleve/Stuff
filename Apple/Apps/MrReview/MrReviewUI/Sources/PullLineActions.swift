import MrReviewAPI
import SwiftUI

struct PullLineActions: View {
    let reader: PullReader
    let file: String
    let side: PullSide
    let line: Int
    let previous: Int?
    var paragraph: [PullLine] = []
    @State private var selection: PullLine?
    @Environment(\.dismiss) private var dismiss
    @State private var before = false
    @State private var chosen: (() -> Void)?

    var body: some View {
        ViewThatFits(in: .vertical) {
            controls.fixedSize(horizontal: false, vertical: true)
            ScrollView { controls }
        }
        .font(ReviewFont.body)
        .padding()
        .presentationCompactAdaptation(.popover)
        .onDisappear {
            // A comment can open another sheet on the phone. Hand off only
            // the explicitly chosen action when the line chooser goes away.
            let action = chosen
            chosen = nil
            action?()
        }
    }

    @ViewBuilder private var controls: some View {
        if paragraph.isEmpty {
            actions(line: line, previous: previous)
        } else if let selection, let number = side == .old ? selection.old : selection.new {
            VStack(alignment: .leading, spacing: 12) {
                Button("Choose another line") { self.selection = nil }
                actions(line: number, previous: side == .new ? selection.old : nil)
            }
        } else {
            ParagraphLines(paragraph: paragraph, side: side) { selection = $0 }
        }
    }

    private func actions(line: Int, previous: Int?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            if let previous {
                Picker("Version", selection: $before) {
                    Text("After line \(line)").tag(false)
                    Text("Before line \(previous)").tag(true)
                }
                .pickerStyle(.segmented)
            } else {
                Text(side == .old ? "Before line \(line)" : "After line \(line)")
                    .font(ReviewFont.headline)
            }
            let activeSide: PullSide = before ? .old : side
            let activeLine = before ? previous ?? line : line
            PullSourceActions(reader: reader, file: file, side: activeSide, line: activeLine) {
                chosen = $0
                dismiss()
            }
            .id(PullPosition(file: file, side: activeSide, line: activeLine))
        }
    }
}

private struct ParagraphLines: View {
    let paragraph: [PullLine]
    let side: PullSide
    let choose: (PullLine) -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading, spacing: style.diff.headingGap) {
            Text("Choose a source line").font(ReviewFont.headline)
            ForEach(paragraph.indices, id: \.self) { index in
                let line = paragraph[index]
                if let number = side == .old ? line.old : line.new {
                    Button { choose(line) } label: {
                        Text(verbatim: "\(number)  \(line.text)")
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, style.diff.lineInset)
                    }
                }
            }
        }
    }
}
