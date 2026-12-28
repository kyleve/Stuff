import SFSafeSymbols
import SwiftUI

struct PassageMenu: View {
    let passage: PassageDiscussion
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let name = passage.target.name
        Menu {
            ForEach(passage.marks) { mark in
                Button(mark.label) {
                    passage.reader.open(mark.id, reveal: false, version: mark.anchor.version)
                }
            }
            if !passage.marks.isEmpty {
                Divider()
            }
            if passage.reader.picking {
                Button("Attach here") { choose(false) }
            } else if passage.reader.summary != nil {
                Button("Comment on this \(name)") { choose(false) }
                Button("Add guidance") { choose(true) }
            }
        } label: {
            let active = passage.marks.contains { passage.reader.selected == $0.id }
            Group {
                if passage.marks.isEmpty {
                    Label("Discuss \(name)", systemSymbol: .plusBubble)
                        .labelStyle(.iconOnly).foregroundStyle(.secondary)
                        .opacity(passage.reader.summary == nil ? 0 : 1)
                } else {
                    Label("\(passage.marks.count)", systemSymbol: .bubbleLeftFill)
                        .accessibilityLabel("\(passage.marks.count) comments and notes")
                        .padding(style.mark.badgeInset)
                        .background(
                            active ? style.discussion.selectedFill : style.discussion.fill,
                            in: .rect(cornerRadius: style.reader.radius),
                        )
                }
            }
            .font(ReviewFont.callout)
            .frame(minWidth: style.mark.actionSize, minHeight: style.mark.actionSize)
            .contentShape(.rect)
        }
        .disabled(passage.marks.isEmpty && passage.reader.summary == nil)
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .help("Discuss \(name)")
        .accessibilityHint(
            "Line from \(passage.target.anchor.page), \(passage.target.excerpt.prefix(80))",
        )
    }

    private func choose(_ guidance: Bool) {
        passage.reader.choose(passage.target, selection: nil, guidance: guidance)
    }
}
