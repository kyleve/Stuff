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
                        style.deck.surface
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
        VStack(spacing: wide ? style.launch.spacing : style.launch.gap) {
            PairIcon(wide: wide)
            Text("Mr Review")
                .font(wide ? style.launch.largeTitle : style.launch.smallTitle)
                .foregroundStyle(style.deck.ink)
                .accessibilityAddTraits(.isHeader)
            if wide {
                Text("Read plans, review code,\nand leave notes in the margins.")
                    .font(ReviewFont.serifBody)
                    .foregroundStyle(.secondary)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, style.launch.inset)
    }
}

private struct PairIcon: View {
    let wide: Bool
    @Environment(\.reviewIcons) private var icons
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let size = wide ? style.launch.largeIconSize : style.launch.smallIconSize
        Image(reviewIcon: icons, dark: style.iconPreview.dark)?
            .renderingMode(.original)
            .resizable()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }
}
