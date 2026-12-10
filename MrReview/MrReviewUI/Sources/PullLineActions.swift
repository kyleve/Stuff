import MrReviewAPI
import SwiftUI

struct PullLineActions: View {
    let reader: PullReader
    let file: String
    let side: PullSide
    let line: Int
    let previous: Int?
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

    private var controls: some View {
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
            .id(activeSide)
        }
    }
}
