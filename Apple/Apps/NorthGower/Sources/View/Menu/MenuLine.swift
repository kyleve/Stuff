import SFSafeSymbols
import SwiftUI

struct MenuLine: View {
    @Environment(\.gameStyle) private var style
    let title: LocalizedStringResource
    let symbol: SFSymbol
    var value: LocalizedStringResource?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: style.panel.spacing) {
                Image(systemSymbol: symbol)
                    .font(.system(size: style.hud.symbolSize)).frame(width: 24)
                let layout = style.panel.stacked
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 3))
                    : AnyLayout(HStackLayout(spacing: 4))
                layout {
                    Text(title)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if !style.panel.stacked {
                        Spacer(minLength: 4)
                    }
                    if let value {
                        Text(value).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 4)
        }
        .buttonStyle(PanelButtonStyle(kind: .tile))
    }
}

#if DEBUG
    #Preview {
        MenuLine(title: .mapCredits, symbol: .infoCircle, action: {}).frame(width: 355).gameRoot()
    }
#endif
