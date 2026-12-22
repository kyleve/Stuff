import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WherePresentation

/// A passport-inspired acknowledgement of the traveler's confirmed stop.
struct RegionWelcomeCard: View {
    let presentation: LocationWelcomeModel.Presentation
    let dismissAction: () -> Void
    let planStayAction: ((Region) -> Void)?

    @State private var artworkModel = RegionArtworkModel<Region, ArtworkPaths>()

    private var regionPaths: ArtworkPaths? {
        artworkModel.artwork(for: presentation.region)
    }

    @Environment(\.stylesheet) private var stylesheet
    @Environment(\.regionStyles) private var regionStyles

    private var welcome: WhereStylesheet.LocationWelcomeStyle {
        stylesheet.locationWelcome
    }

    private var regionStyle: RegionStyle {
        regionStyles.style(for: presentation.region)
    }

    var body: some View {
        VStack(spacing: welcome.contentSpacing) {
            RegionWelcomeStamp(regionStyle: regionStyle, outline: regionPaths?.microprint)

            RegionWelcomeHeading(regionName: presentation.region.localizedName)

            if planStayAction != nil {
                RegionWelcomePlanButton(
                    tint: welcome.ink.apply(to: regionStyle.tint),
                    planStay: planStay,
                )
            }
        }
        .padding(welcome.padding)
        .frame(maxWidth: welcome.maxWidth)
        .background {
            RegionWelcomeBackground(
                welcome: welcome,
                tint: regionStyle.tint,
                microprint: regionPaths?.microprint,
                watermark: regionPaths?.watermark,
            )
        }
        .id(presentation.region)
        .overlay(alignment: .topTrailing) {
            RegionWelcomeDismissButton(
                welcome: welcome,
                tint: regionStyle.tint,
                dismissAction: dismissAction,
            )
        }
        .shadow(
            color: regionStyle.tint.opacity(welcome.glow.opacity),
            radius: welcome.glow.radius,
            y: welcome.glow.offsetY,
        )
        .shadow(
            color: .black.opacity(welcome.lift.opacity),
            radius: welcome.lift.radius,
            y: welcome.lift.offsetY,
        )
        .regionArtworkTask(id: presentation.region, model: artworkModel) { regionOutlinePathCache in
            let region = presentation.region
            async let watermark = regionOutlinePathCache.path(
                for: region,
                resolution: .medium,
            )
            async let microprint = regionOutlinePathCache.path(
                for: region,
                resolution: .micro,
            )
            let (watermarkPath, microprintPath) = await (watermark, microprint)
            return ArtworkPaths(
                watermark: watermarkPath,
                microprint: microprintPath,
            )
        }
    }

    private func planStay() {
        planStayAction?(presentation.region)
    }

    private struct ArtworkPaths {
        let watermark: Path
        let microprint: Path
    }
}

private struct RegionWelcomeHeading: View {
    let regionName: String
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        let welcome = stylesheet.locationWelcome
        VStack(spacing: stylesheet.spacing.small) {
            RegionWelcomeTitle(regionName: regionName, motion: welcome.motion)
                .font(welcome.titleFont)
            Text(.locationWelcomeMessage)
                .font(welcome.messageFont)
                .foregroundStyle(.primary.opacity(welcome.messageOpacity))
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}

private struct RegionWelcomeTitle: View {
    let regionName: String
    let motion: WhereStylesheet.LocationWelcomeStyle.Motion

    var body: some View {
        let title = Text(.locationWelcomeTitle(regionName))
        let sweep = motion.flipboard
        RegionWelcomeReveal(motion: motion, duration: sweep.duration) { elapsed in
            if elapsed < sweep.duration {
                title.textRenderer(RegionWelcomeFlipboard(sweep: sweep, elapsed: elapsed))
            } else {
                // Drawing individual lines can round their positions differently at large sizes.
                title
            }
        }
    }
}

private struct RegionWelcomePlanButton: View {
    let tint: Color
    let planStay: () -> Void
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        Button(
            String(localized: .locationForecastEditStay),
            systemSymbol: .calendarBadgeClock,
            action: planStay,
        )
        .buttonStyle(LocationForecastEndorsementButtonStyle(
            tint: tint,
            expands: true,
            controls: stylesheet.locationForecast.controls,
            ink: stylesheet.locationForecast.ink,
        ))
    }
}

#if DEBUG
    import SnapshotKit

    extension RegionWelcomeCard: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            snapshot(name: "Welcome", region: .newYork, configurations: .componentRepresentative)
            snapshot(name: "France", region: .france, configurations: .componentLightDark)
        }

        private static func snapshot(
            name: String,
            region: Region,
            configurations: [SnapshotConfiguration],
        ) -> SnapshotCase {
            let cache = PreviewSupport.snapshotArtworkCache
            return whereThemeSnapshot(
                name: name,
                configurations: configurations,
                measurementReadiness: .immediate,
                prepareForCapture: {
                    _ = await cache.path(for: region, resolution: .medium)
                    _ = await cache.path(for: region, resolution: .micro)
                },
            ) {
                RegionWelcomeCard(
                    presentation: .init(region: region),
                    dismissAction: {},
                    planStayAction: { _ in },
                )
                .padding(24)
                .background(.background)
                .environment(\.regionOutlinePathCache, cache)
            }
        }
    }

    #Preview {
        RegionWelcomeCard.snapshotPreviews
    }
#endif
