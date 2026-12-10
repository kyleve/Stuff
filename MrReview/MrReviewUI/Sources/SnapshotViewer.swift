import SFSafeSymbols
import SwiftUI

struct SnapshotViewer: View {
    enum Mode: String, CaseIterable {
        case pair = "Both"
        case flip = "Flip"
        case wipe = "Overlay"
        case difference = "Pixel difference"
    }

    let before: SnapshotImage?
    let after: SnapshotImage?
    var compact = false
    @State private var mode = Mode.pair
    @State private var old = false
    @State private var split = 0.5
    @State private var zoom: CGFloat = 1
    @State private var offset = CGSize.zero
    @State private var result: SnapshotPixels.Difference?
    @State private var failure: String?
    @Environment(\.reviewStyle) private var style

    var body: some View {
        VStack(alignment: .leading) {
            dimensions
            if !compact {
                controls
            }
            if mode == .wipe {
                Slider(value: $split, in: 0 ... 1) { Text("Before width") }
                    .accessibilityValue(Text(split, format: .percent))
                    .accessibilityAdjustableAction {
                        split = min(1, max(0, split + ($0 == .increment ? 0.05 : -0.05)))
                    }
                HStack {
                    Button("Less before") { split = max(0, split - 0.05) }.keyboardShortcut(
                        "-",
                        modifiers: [.option],
                    )
                    Button("More before") { split = min(1, split + 0.05) }.keyboardShortcut(
                        "=",
                        modifiers: [.option],
                    )
                }.font(ReviewFont.caption)
            }
            canvas.frame(height: compact ? style.diff.thumbnailHeight : style.diff.imageHeight)
            if mode == .difference {
                legend
            }
        }
        .task(id: mode) {
            guard mode == .difference, result == nil, let before, let after else { return }
            failure = nil
            do {
                let value = try await after.compare(before)
                if !Task.isCancelled {
                    result = value
                }
            } catch {
                if !Task.isCancelled {
                    failure = error.localizedDescription
                }
            }
        }
    }

    private var dimensions: some View {
        VStack(alignment: .leading) {
            if let image = before?.image {
                Text("Before · \(image.width) × \(image.height)")
            }
            if let image = after?.image {
                Text("After · \(image.width) × \(image.height)")
            }
        }.font(ReviewFont.caption).monospacedDigit()
    }

    private var controls: some View {
        ViewThatFits {
            HStack { modes; magnification }
            VStack(alignment: .leading) { modes; magnification }
        }
    }

    @ViewBuilder private var modes: some View {
        if before != nil, after != nil {
            Picker("Comparison", selection: $mode) {
                ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.menu)
            if mode == .flip {
                Button(old ? "Before · Show after" : "After · Show before") { old.toggle() }
            }
        }
    }

    private var magnification: some View {
        HStack {
            Button("Zoom out", systemSymbol: .minusMagnifyingglass) { zoom = max(
                1,
                zoom / 2,
            ); if zoom == 1 {
                offset = .zero
            } }.disabled(zoom <= 1)
            Button("Zoom in", systemSymbol: .plusMagnifyingglass) { zoom = min(32, zoom * 2) }
                .disabled(zoom >= 32)
            Button("Fit") { zoom = 1; offset = .zero }
        }
    }

    @ViewBuilder private var canvas: some View {
        if mode == .difference, result == nil {
            if let failure {
                Text(failure)
            } else {
                ProgressView("Comparing pixels")
            }
        } else {
            SnapshotCanvas(
                before: before?.image,
                after: after?.image,
                difference: result?.image,
                mode: mode,
                old: old,
                split: $split,
                zoom: $zoom,
                offset: $offset,
            )
        }
    }

    @ViewBuilder private var legend: some View {
        if let result {
            if result.matchingTranslucent {
                Text(
                    "Some translucent pixels look equal after decoding. Rounding can hide small color changes in the original files.",
                )
                .font(ReviewFont.callout)
            }
            Text(
                "\(result.changed) changed decoded pixels (bright) · \(result.onlyBefore) before only and \(result.onlyAfter) after only (striped)",
            )
            Text(
                "Dim pixels match after conversion to 16-bit premultiplied sRGB. The top left corners align at native resolution. Pixel changes alone cannot tell you whether a change was intended.",
            )
            .font(ReviewFont.caption)
        }
    }
}
