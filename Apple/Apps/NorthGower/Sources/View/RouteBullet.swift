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

#if DEBUG
    #Preview { RouteBullet(size: 34).gameRoot() }
#endif
