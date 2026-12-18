import SFSafeSymbols
import SwiftUI
import WherePresentation

/// The arrival mark and cancellation lines are pressed onto the page together.
struct RegionWelcomeStamp: View {
    let regionStyle: RegionStyle
    let outline: Path?
    @Environment(\.stylesheet) private var stylesheet
    @State private var replayCount = 0

    var body: some View {
        let welcome = stylesheet.locationWelcome
        let stamp = welcome.stamp
        let ink = welcome.ink.apply(to: regionStyle.tint)
        HStack(spacing: stamp.lines.gap) {
            CancellationLines(style: stamp.lines, ink: ink)
            let seal = ArrivalSeal(style: stamp, ink: ink, regionStyle: regionStyle)
            if welcome.motion.usesSpatialMotion, outline?.isEmpty == false {
                ReplayStampButton(seal: seal) { replayCount += 1 }
            } else {
                seal.accessibilityHidden(true)
            }
            CancellationLines(style: stamp.lines, ink: ink)
                .scaleEffect(x: -1, y: 1)
        }
        .frame(height: stamp.diameter)
        .modifier(RegionWelcomeImpression(welcome: welcome))
        .overlay {
            // A cold cache can take longer than the burst. Start its clock
            // once there is ink to draw, and restart only this layer on tap.
            if let outline, !outline.isEmpty {
                StampBurstOverlay(
                    welcome: welcome,
                    tint: regionStyle.tint,
                    outline: outline,
                    delay: replayCount == 0 ? welcome.motion.stamp.impact : 0,
                )
                .id(replayCount)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
        }
    }
}

private struct ReplayStampButton: View {
    let seal: ArrivalSeal
    let replay: () -> Void

    var body: some View {
        Button(action: replay) {
            seal.contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(.locationWelcomeReplayBurst))
        // Announce the destination and the card's primary actions before the extra effect.
        .accessibilitySortPriority(-1)
    }
}

private struct StampBurstOverlay: View {
    let welcome: WhereStylesheet.LocationWelcomeStyle
    let tint: Color
    let outline: Path
    let delay: TimeInterval

    var body: some View {
        let duration = welcome.motion.stamp.burst
        RegionWelcomeReveal(motion: welcome.motion, duration: delay + duration) { elapsed in
            ZStack {
                if elapsed > delay, elapsed < delay + duration {
                    RegionWelcomeBurst(
                        progress: (elapsed - delay) / duration,
                        tint: tint,
                        style: welcome.stamp,
                        outline: outline,
                    )
                }
            }
        }
    }
}

struct ArrivalSeal: View {
    let style: WhereStylesheet.LocationWelcomeStyle.Stamp
    let ink: Color
    let regionStyle: RegionStyle
    var preview: WhereStylesheet.RegionPickerStyle.Preview?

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
                .modifier(SealPress(value: regionStyle.emoji, preview: preview))
            SealSymbols(style: style, symbol: regionStyle.symbol, preview: preview)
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
    let preview: WhereStylesheet.RegionPickerStyle.Preview?

    var body: some View {
        ForEach([-1.0, 1.0], id: \.self) { side in
            Image(systemSymbol: .starFill)
                .font(style.starFont)
                .offset(x: side * style.symbolRadius)
        }
        Image(systemSymbol: symbol)
            .font(style.symbolFont)
            .modifier(SealPress(value: symbol, preview: preview))
            .offset(y: style.symbolRadius)
    }
}

/// Only the editor opts in. The real arrival presses its entire impression once.
private struct SealPress<Value: Equatable>: ViewModifier {
    let value: Value
    let preview: WhereStylesheet.RegionPickerStyle.Preview?
    @MotionIsStatic private var isStatic

    func body(content: Content) -> some View {
        if let preview, preview.usesSpatialMotion, !isStatic {
            content.keyframeAnimator(initialValue: CGFloat(1), trigger: value) { glyph, scale in
                glyph.scaleEffect(scale)
            } keyframes: { _ in
                MoveKeyframe(preview.liftedScale)
                CubicKeyframe(preview.pressedScale, duration: preview.press)
                SpringKeyframe(1, duration: preview.settle, spring: .snappy)
            }
        } else {
            content
        }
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
