import SwiftUI

struct PairPage<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.reviewStyle) private var style

    var body: some View {
        GeometryReader { area in
            let wide = area.size.width >= style.launch.splitWidth
            let cover = wide ? area.size.width * style.launch.coverFraction : nil
            // Keep the same form mounted when a window crosses the breakpoint.
            let layout = wide ? AnyLayout(HStackLayout(spacing: 0)) :
                AnyLayout(VStackLayout(spacing: 0))
            ScrollView {
                layout {
                    PairTitle(wide: wide)
                        .frame(width: cover)
                    content
                        .padding(style.launch.inset)
                        .frame(maxWidth: style.launch.width)
                        .frame(maxWidth: .infinity)
                }
                .frame(minHeight: area.size.height, alignment: wide ? .center : .top)
            }
            .scrollDismissesKeyboard(.interactively)
            .background {
                HStack(spacing: 0) {
                    style.launch.paper.frame(width: cover)
                    if wide {
                        Divider()
                        Color(.systemBackground)
                    }
                }.ignoresSafeArea()
            }
        }
    }
}

private struct PairTitle: View {
    let wide: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let size = wide ? style.launch.largeArt : style.launch.smallArt
        VStack(spacing: wide ? style.launch.spacing : style.launch.gap) {
            PairIllustration().frame(width: size.width, height: size.height)
            Text("Mr Review")
                .font(wide ? style.launch.largeTitle : style.launch.smallTitle)
                .accessibilityAddTraits(.isHeader)
            if wide {
                Text("Read plans, review code,\nand leave notes in the margins.")
                    .font(.system(.body, design: .serif))
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, style.launch.inset)
    }
}
