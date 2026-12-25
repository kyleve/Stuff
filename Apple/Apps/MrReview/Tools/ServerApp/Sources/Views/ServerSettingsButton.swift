import SFSafeSymbols
import SwiftUI

struct ServerSettingsButton: View {
    let model: ServerModel
    @State private var hovered = false

    var body: some View {
        Button {
            model.page = .settings
        } label: {
            Label(ServerPage.settings.title, systemSymbol: ServerPage.settings.symbol)
                .labelStyle(.titleAndIcon)
                .fontWeight(selected ? .semibold : .regular)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .frame(minHeight: 32)
                .background(fill, in: .rect(cornerRadius: 8))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
    }

    private var selected: Bool {
        model.page == .settings
    }

    private var fill: Color {
        if selected {
            return .primary.opacity(0.1)
        }
        return hovered ? .primary.opacity(0.05) : .clear
    }
}
