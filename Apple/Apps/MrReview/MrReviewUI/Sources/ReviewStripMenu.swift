import SFSafeSymbols
import SwiftUI

struct ReviewStripMenu<Target: Hashable>: View {
    let map: ReviewMap<Target>
    let name: String
    let position: String
    let distance: String
    let label: (Int) -> String
    let jump: (Target) -> Void
    @Environment(\.threadCommands) private var threads
    @Environment(\.reviewStyle) private var style

    private var progress: String {
        name + " · " + distance
    }

    var body: some View {
        Menu {
            if let threads {
                Section("Discussion") { ThreadButtons(commands: threads) }
            }
            Text(verbatim: progress)
            ForEach(map.stops.indices, id: \.self) { i in
                Button(label(i)) { jump(map.stops[i].id) }
            }
        } label: {
            VStack(alignment: .leading, spacing: style.strip.labelGap) {
                HStack(spacing: style.strip.labelGap) {
                    Text(verbatim: name).font(style.strip.titleFont).foregroundStyle(style.deck.ink)
                        .lineLimit(1).truncationMode(.middle)
                    Image(systemSymbol: .chevronDown).font(ReviewFont.caption)
                        .foregroundStyle(.secondary)
                }
                Text(verbatim: position).font(style.strip.detailFont).monospacedDigit()
                    .foregroundStyle(style.deck.muted)
                    .lineLimit(style.strip.largeText ? 2 : 1, reservesSpace: true)
            }
            .frame(maxWidth: .infinity, minHeight: style.strip.target, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Jump in review")
        .accessibilityValue(name + " · " + position)
        .help(progress)
    }
}
