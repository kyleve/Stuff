import SFSafeSymbols
import SwiftUI

struct NavigatorMode: View {
    let rail: Bool
    let change: () -> Void
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let appearance = style.navigation
        let name = rail ? "Show full file tree" : "Show compact file rail"
        Button(action: change) {
            HStack(spacing: appearance.spacing) {
                Image(systemSymbol: .sidebarLeading).font(appearance.switchIcon)
                if !appearance.iconOnly {
                    Text(rail ? "Tree" : "Rail").font(appearance.switchFont).lineLimit(1)
                }
            }
            .padding(appearance.inset)
            .foregroundStyle(style.strip.pin)
            .background(
                style.strip.current.opacity(0.55),
                in: .rect(cornerRadius: appearance.radius),
            )
            .frame(minWidth: appearance.target, minHeight: appearance.target)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .help(name)
    }
}

#if DEBUG
    #Preview("File rail switch") { NavigatorMode(rail: true, change: {}).reviewRoot() }
#endif
