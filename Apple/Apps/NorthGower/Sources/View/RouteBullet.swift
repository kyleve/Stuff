import SwiftUI

struct RouteBullet: View {
    @Environment(\.gameStyle) private var style
    let route: VehicleLabels.Route
    let size: CGFloat

    var body: some View {
        switch route {
            case .one: circle(.garageRoute, background: style.garage.route, ink: .white)
            case .five: LineFive(size: size)
            case .powell: HydeSign(size: size)
            case .church: circle(.garageJ, background: style.garage.church, ink: style.ink)
            case .judah: circle(.garageN, background: style.garage.judah, ink: .white)
            case .third: circle(.garageT, background: style.garage.third, ink: .white)
        }
    }

    private func circle(
        _ letter: LocalizedStringResource,
        background: Color,
        ink: Color,
    ) -> some View {
        RouteCircle(letter: letter, size: size, background: background, ink: ink)
    }
}

private struct RouteCircle: View {
    let letter: LocalizedStringResource
    let size: CGFloat
    let background: Color
    let ink: Color

    var body: some View {
        Text(letter)
            .font(.system(size: size * 0.73, weight: .bold))
            .frame(width: size, height: size)
            .foregroundStyle(ink)
            .background(background, in: Circle())
            .accessibilityHidden(true)
    }
}

private struct HydeSign: View {
    @Environment(\.gameStyle) private var style
    let size: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: size * 0.18)
        Text(.garagePh)
            .font(.system(size: size * 0.65, weight: .bold))
            .frame(width: size * 1.39, height: size)
            .foregroundStyle(style.garage.gold)
            .background(style.garage.maroon, in: shape)
            .overlay(shape.strokeBorder(style.garage.gold, lineWidth: 1))
            .accessibilityHidden(true)
    }
}

private struct LineFive: View {
    @Environment(\.gameStyle) private var style
    let size: CGFloat

    var body: some View {
        Text(.garageLine)
            .font(.system(size: size * 0.76, weight: .black))
            .frame(width: size, height: size)
            .foregroundStyle(.black)
            .background {
                VStack(spacing: 0) {
                    style.garage.lineTop
                    style.garage.lineBottom
                }
                .clipShape(RoundedRectangle(cornerRadius: size * 0.15))
            }
            .accessibilityHidden(true)
    }
}

#if DEBUG
    #Preview {
        HStack {
            ForEach(Vehicle.allCases, id: \.self) { vehicle in
                if let route = vehicle.labels.route {
                    RouteBullet(route: route, size: 34)
                }
            }
        }.gameRoot()
    }
#endif
