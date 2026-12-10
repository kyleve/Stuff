import SwiftUI

struct ReviewStripMenu<Target: Hashable>: View {
    let map: ReviewMap<Target>
    let name: String
    let position: String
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
            let name = Text(verbatim: name).fontWeight(.medium)
            let position = Text(verbatim: position).font(ReviewFont.caption).monospacedDigit()
                .foregroundStyle(.secondary)
            ViewThatFits(in: .horizontal) {
                HStack { name; position }.fixedSize()
                VStack(alignment: .leading, spacing: 0) {
                    name.lineLimit(2).truncationMode(.middle)
                    position.fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(minHeight: style.strip.target)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Jump in review")
        .accessibilityValue(name + " · " + position)
    }
}
