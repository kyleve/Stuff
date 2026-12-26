import SwiftUI

struct CreditsPanel: View {
    @Environment(\.gameStyle) private var style
    let contents: String
    let close: () -> Void

    var body: some View {
        VStack(spacing: style.panel.margin) {
            HStack {
                Text(.mapCredits).font(.title2.bold())
                Spacer()
                ToolbarAction(title: .mapBack, icon: .xmark, action: close)
                    .buttonStyle(InstrumentStyle())
            }
            ScrollView {
                Text(verbatim: contents)
                    .font(.callout)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
        }
        .foregroundStyle(.white)
        .padding(style.panel.margin)
        .frame(maxWidth: 660, maxHeight: 814)
        .background(style.panel.background, in: RoundedRectangle(cornerRadius: style.panel.radius))
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(style.panel.shade.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
    }
}

#if DEBUG
    #Preview { CreditsPanel(contents: "North Gower • 1971 Opel GT", close: {}).gameRoot() }
#endif
