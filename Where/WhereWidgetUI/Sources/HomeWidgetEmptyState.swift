import SFSafeSymbols
import SwiftUI
import WherePresentation

struct HomeWidgetEmptyState: View {
    let symbol: SFSymbol
    let title: String

    @Environment(\.widgetStylesheet) private var stylesheet

    var body: some View {
        VStack(alignment: .leading, spacing: stylesheet.xSmall) {
            Image(systemSymbol: symbol)
                .font(.title3)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
    }
}

#if DEBUG
    #Preview {
        HomeWidgetEmptyState(symbol: .locationSlash, title: WherePresenceFormat.todayEmpty)
            .whereWidgetRoot(theme: .standard)
    }
#endif
