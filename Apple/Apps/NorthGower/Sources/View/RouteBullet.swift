import SwiftUI

struct RouteBullet: View {
    @Environment(\.gameStyle) private var style
    let size: CGFloat

    var body: some View {
        Text(.garageRoute)
            .font(.system(size: size * 0.73, weight: .bold))
            .frame(width: size, height: size)
            .foregroundStyle(.white)
            .background(style.garage.route, in: Circle())
            .accessibilityHidden(true)
    }
}

struct LineFive: View {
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
    #Preview { HStack { RouteBullet(size: 34); LineFive(size: 34) }.gameRoot() }
#endif
