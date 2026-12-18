import RegionKit
import SwiftUI
import WhereCore
import WherePresentation

/// Keep the chosen details visible when the card has scrolled offscreen.
struct RegionSealHeading: View {
    let title: String
    let appearance: RegionAppearance
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        HStack(spacing: stylesheet.spacing.medium) {
            Text(title)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            RegionSealSample(appearance: appearance)
        }
    }
}

private struct RegionSealSample: View {
    let appearance: RegionAppearance
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let welcome = stylesheet.locationWelcome
        let preview = stylesheet.regionPicker.preview
        let style = RegionStyle(appearance)
        ArrivalSeal(
            style: welcome.stamp,
            ink: welcome.ink.apply(to: style.tint),
            regionStyle: style,
            preview: preview,
        )
        .scaleEffect(preview.sealDiameter / welcome.stamp.diameter)
        .frame(width: preview.sealDiameter, height: preview.sealDiameter)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

#if DEBUG
    #Preview {
        RegionSealHeading(
            title: String(localized: .regionCustomizeEmoji),
            appearance: RegionAppearanceCatalog.defaultAppearance(for: .california),
        )
        .whereBroadwayRoot()
    }
#endif
