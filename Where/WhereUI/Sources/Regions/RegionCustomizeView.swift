import RegionKit
import SnapshotKit
import SwiftUI
import WhereCore

/// Region customization with navigation-bar actions, used by standalone previews and Flyover.
struct RegionCustomizeView: View {
    let draft: PrimaryRegionDraft
    var onBack: () -> Void = {}
    var onFinish: () -> Void = {}

    var body: some View {
        RegionCustomizationSteps(
            draft: draft,
            onBack: onBack,
            onFinish: onFinish,
        ) { region, appearance in
            RegionAppearanceEditor(region: region, appearance: appearance)
        } controls: { actions in
            RegionCustomizationToolbar(actions: actions)
        }
    }
}

private struct RegionCustomizationToolbar: ViewModifier {
    let actions: RegionCustomizationActions

    func body(content: Content) -> some View {
        content.toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button(String(localized: .onboardingBack), action: actions.back)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(String(localized: actions.nextTitle), action: actions.next)
            }
        }
    }
}

#if DEBUG
    extension RegionCustomizeView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            whereSnapshot(
                name: "Editor",
                configurations: .fullContentPhoneLightDark,
                measurementReadiness: .immediate,
            ) {
                NavigationStack {
                    RegionCustomizeView(draft: PreviewSupport.primaryRegionDraft())
                }
            }

            whereSnapshot(
                name: "France",
                configurations: .fullContentPhoneLightDark,
                measurementReadiness: .immediate,
                prepareForCapture: {
                    await PreviewSupport.loadCardArtwork(
                        for: [.france],
                        cache: PreviewSupport.snapshotArtworkCache,
                    )
                },
            ) {
                NavigationStack {
                    RegionCustomizeView(draft: PrimaryRegionDraft(existing: [
                        PrimaryRegion(region: .france, appearance: nil, order: 0),
                    ]))
                }
            }

            whereSnapshot(
                name: "NeutralEditor",
                configurations: .fullContentPhoneLightDark,
                measurementReadiness: .immediate,
            ) {
                NavigationStack {
                    RegionCustomizeView(draft: neutralPreviewDraft())
                }
            }
        }

        private static func neutralPreviewDraft() -> PrimaryRegionDraft {
            let draft = PreviewSupport.primaryRegionDraft()
            draft[appearanceFor: .california].color = .slate
            return draft
        }
    }

    #Preview("Stepping") {
        RegionCustomizeView.snapshotPreviews
    }
#endif

#if DEBUG
    extension RegionCustomizeView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData.hosted(
            RegionCustomizeView.self,
            title: "Customize Regions",
        ) { _ in
            RegionCustomizeView(
                draft: PreviewSupport.primaryRegionDraft(),
            )
        }
    }
#endif
