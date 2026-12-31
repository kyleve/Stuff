import SFSafeSymbols
import SwiftUI

struct VehicleBadge: View {
    @Environment(\.gameStyle) private var style
    let vehicle: Vehicle
    let small: Bool
    var includesNumber = true

    var body: some View {
        HStack(spacing: small ? 5 : 10) {
            switch vehicle {
                case .opel: Blitz().frame(width: small ? 31 : 53, height: small ? 23 : 39)
                case .r68: RouteBullet(size: small ? 23 : 36)
                case .gvb15g: LineFive(size: small ? 23 : 36)
            }
            Text(vehicle.name).textCase(.uppercase)
                .font(small ? style.hud.smallBadgeFont : style.hud.badgeFont)
            if includesNumber {
                Text(vehicle.number)
                    .font(small ? style.hud.smallYearFont : style.hud.yearFont)
                    .padding(.horizontal, small ? 5 : 8)
                    .background(style.orange, in: NumberPlate())
                    .foregroundStyle(style.ink)
            }
            Image(systemSymbol: .chevronDown)
                .font(.system(size: small ? 12 : 16, weight: .bold))
        }
        .fixedSize()
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.65), radius: 5, y: 2)
        .accessibilityHidden(true)
    }
}

private struct Blitz: View {
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 66, y: size.height / 48)
            context.stroke(
                Path(ellipseIn: CGRect(x: 13, y: 4, width: 40, height: 40)),
                with: .color(.white),
                lineWidth: 4.3,
            )
            var bolt = Path()
            bolt.addLines([
                CGPoint(x: 1, y: 18.5),
                CGPoint(x: 36, y: 18.5),
                CGPoint(x: 32.7, y: 22.3),
                CGPoint(x: 65, y: 29.5),
                CGPoint(x: 30, y: 29.5),
                CGPoint(x: 33.3, y: 25.7),
            ])
            bolt.closeSubpath()
            context.fill(bolt, with: .color(.white))
        }
    }
}

private struct NumberPlate: Shape {
    func path(in rect: CGRect) -> Path {
        let slope = rect.height * 0.16
        var path = Path()
        path.move(to: CGPoint(x: slope, y: 0))
        path.addLine(to: CGPoint(x: rect.width, y: 0))
        path.addLine(to: CGPoint(x: rect.width - slope, y: rect.height))
        path.addLine(to: CGPoint(x: 0, y: rect.height))
        path.closeSubpath()
        return path
    }
}

#if DEBUG
    #Preview {
        VStack {
            VehicleBadge(vehicle: .opel, small: false)
            VehicleBadge(vehicle: .r68, small: true)
        }.gameRoot()
    }
#endif
