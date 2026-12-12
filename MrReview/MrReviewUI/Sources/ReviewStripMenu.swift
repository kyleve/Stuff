import SFSafeSymbols
import SwiftUI

struct ReviewStripMenu<Target: Hashable>: View {
    let map: ReviewMap<Target>
    let name: String
    let position: String
    let fraction: Double
    let ticks: [Double]
    let percent: String
    let label: (Int) -> String
    let jump: (Target) -> Void
    @Environment(\.threadCommands) private var threads
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Menu {
            if let threads {
                Section("Discussion") { ThreadButtons(commands: threads) }
            }
            ForEach(map.stops.indices, id: \.self) { i in
                Button(label(i)) { jump(map.stops[i].id) }
            }
        } label: {
            VStack(spacing: 0) {
                HStack(spacing: style.strip.labelGap) {
                    Text(verbatim: name).fontWeight(.semibold)
                        .lineLimit(1).truncationMode(.middle)
                    Image(systemSymbol: .chevronDown).font(ReviewFont.caption)
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Text(verbatim: percent).font(ReviewFont.caption).monospacedDigit()
                        .foregroundStyle(.secondary).fixedSize()
                }
                ReviewPositionRail(fraction: fraction, ticks: ticks)
                    .frame(height: style.strip.drawingHeight)
            }
            .frame(minHeight: style.strip.target)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Jump in review")
        .accessibilityValue(name + " · " + position)
        .help(name + " · " + percent + (map.unit == .file ? " through file" : " through page"))
    }
}

/// Show changes at the scale of this file, even when it occupies less than
/// a pixel on the whole-review map.
private struct ReviewPositionRail: View {
    let fraction: Double
    let ticks: [Double]
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Canvas { context, size in
            draw(in: &context, size: size)
        }
    }

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let height = style.strip.railHeight
        let y = (size.height - height) / 2
        let rail = CGRect(x: 0, y: y, width: size.width, height: height)
        let path = Path(roundedRect: rail, cornerRadius: height / 2)
        context.clip(to: path)
        context.fill(path, with: .color(style.strip.remaining))
        context.fill(
            Path(CGRect(x: 0, y: y, width: size.width * fraction, height: height)),
            with: .color(style.strip.pin),
        )
        var last: CGFloat = 0
        for tick in ticks {
            let x = size.width * tick
            guard x - last >= height, size.width - x >= height else { continue }
            context.fill(
                Path(CGRect(x: x, y: y, width: 1, height: height)),
                with: .color(Color(.systemBackground)),
            )
            last = x
        }
    }
}
