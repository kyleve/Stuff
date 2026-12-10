import SFSafeSymbols
import SwiftUI

/// The paper, ink and highlighter keep their printed colors in both appearances.
/// Scale the whole drawing together so the note stays beside the highlighted line.
struct PairIllustration: View {
    private let size = CGSize(width: 184, height: 167)

    var body: some View {
        GeometryReader { area in
            ZStack {
                RuledPaper()
                    .rotationEffect(.degrees(9))
                    .offset(x: 5, y: 2)
                MarkedPage()
                    .rotationEffect(.degrees(-6))
                    .offset(x: -2, y: -1)
                ReviewBubble()
                    .rotationEffect(.degrees(7))
                    .offset(x: 57, y: -8)
            }
            .frame(width: size.width, height: size.height)
            .scaleEffect(min(area.size.width / size.width, area.size.height / size.height))
            .position(x: area.size.width / 2, y: area.size.height / 2)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

private struct RuledPaper: View {
    var body: some View {
        Canvas { context, size in
            let blue = Color(red: 0.79, green: 0.85, blue: 0.92)
            for y in stride(from: CGFloat(9), to: size.height, by: 10) {
                context.fill(
                    Path(CGRect(x: 0, y: y, width: size.width, height: 1)),
                    with: .color(blue),
                )
            }
        }
        .background(Color(red: 0.95, green: 0.97, blue: 1))
        .modifier(PaperEdge())
    }
}

private struct MarkedPage: View {
    var body: some View {
        Canvas { context, _ in
            Self.drawPage(in: context)
        }
        .background(Color(red: 1, green: 0.996, blue: 0.985))
        .modifier(PaperEdge())
    }

    private nonisolated static func drawPage(in context: GraphicsContext) {
        let ink = Color(red: 0.12, green: 0.14, blue: 0.2)
        let title = Text(verbatim: "Review").font(.system(
            size: 17,
            weight: .bold,
            design: .serif,
        )).foregroundStyle(ink)
        context.draw(title, at: CGPoint(x: 16, y: 21), anchor: .topLeading)
        func line(
            _ y: CGFloat,
            _ width: CGFloat,
            _ color: Color = Color(white: 0.64),
            height: CGFloat = 3,
            x: CGFloat = 16,
        ) {
            let rect = CGRect(x: x, y: y, width: width, height: height)
            context.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(color))
        }
        line(53, 90)
        line(62, 90)
        line(70, 85, Color(red: 1, green: 0.9, blue: 0.58), height: 11, x: 12)
        line(74, 77, Color(white: 0.43))
        line(86, 57)
        line(102, 38, ink.opacity(0.75), height: 4)
        line(112, 90)
        line(121, 57)
    }
}

private struct PaperEdge: ViewModifier {
    func body(content: Content) -> some View {
        let sheet = RoundedRectangle(cornerRadius: 5)
        content.frame(width: 122, height: 153)
            .clipShape(sheet)
            .overlay(sheet.strokeBorder(.black.opacity(0.13)))
            .compositingGroup()
            .shadow(color: .black.opacity(0.11), radius: 7, y: 5)
    }
}

private struct ReviewBubble: View {
    var body: some View {
        let blue = Color(red: 0.02, green: 0.38, blue: 0.85)
        Image(systemSymbol: .bubbleLeftFill)
            .resizable()
            .foregroundStyle(LinearGradient(
                colors: [Color(red: 0.2, green: 0.55, blue: 1), blue],
                startPoint: .top,
                endPoint: .bottom,
            ))
            .frame(width: 65, height: 54)
            .shadow(color: blue.opacity(0.3), radius: 5, y: 4)
            .overlay {
                Image(systemSymbol: .checkmark).font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .offset(y: -4)
            }
    }
}

#if DEBUG
    #Preview("Pairing illustration") {
        PairIllustration().frame(width: 184, height: 167).padding()
    }
#endif
