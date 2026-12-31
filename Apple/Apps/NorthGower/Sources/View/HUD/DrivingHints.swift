import SwiftUI

struct DrivingHints: View {
    @Environment(\.gameStyle) private var style

    let onRails: Bool

    var body: some View {
        HStack(spacing: 7) {
            Keys(text: onRails ? "W S" : "W A S D")
            Text(.controlDrive)
            if onRails {
                Keys(text: "A D").padding(.leading, 9)
                Text(.trackChange)
            }
            Keys(text: String(localized: .controlSpace)).padding(.leading, 9)
            Text(.controlHandbrake)
            Keys(text: "R").padding(.leading, 9)
            Text(.controlReset)
        }
        .font(.footnote.weight(.semibold))
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(style.hud.glass.opacity(0.84), in: Capsule())
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct Keys: View {
    @Environment(\.gameStyle) private var style
    let text: String

    var body: some View {
        Text(verbatim: text).textCase(.uppercase)
            .font(.caption2.monospaced().bold())
            .padding(.horizontal, 7).padding(.vertical, 3)
            .background(style.hud.glass, in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(
                style.hud.border,
                lineWidth: 0.8,
            ))
            .fixedSize()
    }
}

#if DEBUG
    #Preview { DrivingHints(onRails: true).gameRoot() }
#endif
