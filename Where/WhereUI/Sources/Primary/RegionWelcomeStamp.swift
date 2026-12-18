import SFSafeSymbols
import SwiftUI
import WherePresentation

/// The arrival mark and cancellation lines are pressed onto the page together.
struct RegionWelcomeStamp: View {
    let regionStyle: RegionStyle
    let outline: Path?
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let welcome = stylesheet.locationWelcome
        let stamp = welcome.stamp
        let ink = welcome.ink.apply(to: regionStyle.tint)
        HStack(spacing: stamp.lines.gap) {
            CancellationLines(style: stamp.lines, ink: ink)
            ArrivalSeal(style: stamp, ink: ink, regionStyle: regionStyle)
            CancellationLines(style: stamp.lines, ink: ink)
                .scaleEffect(x: -1, y: 1)
        }
        .frame(height: stamp.diameter)
        .modifier(RegionWelcomeImpression(
            welcome: welcome,
            tint: regionStyle.tint,
            outline: outline,
        ))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct ArrivalSeal: View {
    let style: WhereStylesheet.LocationWelcomeStyle.Stamp
    let ink: Color
    let regionStyle: RegionStyle

    var body: some View {
        ZStack {
            SealRings(style: style)
            StampArcText(
                text: String(localized: .locationWelcomeStamp).localizedUppercase,
                size: style.diameter,
                tint: ink,
                style: style.lettering,
            )
            Text(verbatim: regionStyle.emoji)
                .font(style.emojiFont)
            SealSymbols(style: style, symbol: regionStyle.symbol)
        }
        .foregroundStyle(ink)
        .frame(width: style.diameter, height: style.diameter)
        .background(.background.opacity(style.paperOpacity), in: Circle())
        .rotationEffect(.degrees(style.angle))
    }
}

private struct SealRings: View {
    let style: WhereStylesheet.LocationWelcomeStyle.Stamp

    var body: some View {
        Circle()
            .strokeBorder(lineWidth: style.rimWidth)
        Circle()
            .strokeBorder(lineWidth: style.hairline)
            .padding(style.rimInset)
        Circle()
            .strokeBorder(style: style.perforation)
            .padding(style.innerInset)
    }
}

private struct SealSymbols: View {
    let style: WhereStylesheet.LocationWelcomeStyle.Stamp
    let symbol: SFSymbol

    var body: some View {
        ForEach([-1.0, 1.0], id: \.self) { side in
            Image(systemSymbol: .starFill)
                .font(style.starFont)
                .offset(x: side * style.symbolRadius)
        }
        Image(systemSymbol: symbol)
            .font(style.symbolFont)
            .offset(y: style.symbolRadius)
    }
}

private struct CancellationLines: View {
    let style: WhereStylesheet.LocationWelcomeStyle.Stamp.Lines
    let ink: Color

    var body: some View {
        Canvas { context, size in
            var waves = Path()
            for row in -1 ... 1 {
                let y = size.height / 2 + CGFloat(row) * style.spacing
                waves.move(to: CGPoint(x: 0, y: y))
                waves.addCurve(
                    to: CGPoint(x: size.width, y: y),
                    control1: CGPoint(x: size.width / 3, y: y - style.waveHeight),
                    control2: CGPoint(x: size.width * 2 / 3, y: y + style.waveHeight),
                )
            }
            let stroke = GraphicsContext.Shading.linearGradient(
                Gradient(colors: [.clear, ink.opacity(style.opacity)]),
                startPoint: .zero,
                endPoint: CGPoint(x: size.width, y: 0),
            )
            context.stroke(waves, with: stroke, lineWidth: style.width)
        }
    }
}

#if DEBUG
    #Preview {
        RegionWelcomeCard(
            presentation: .init(region: .newYork),
            dismissAction: {},
            planStayAction: { _ in },
        )
        .whereBroadwayRoot()
    }
#endif
