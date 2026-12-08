import RegionKit
import SnapshotKit
import SwiftUI

/// Mounts a fresh picker model for each visit while the caller retains the edit draft.
struct RegionPickerView: View {
    private let makeModel: () -> RegionPickerModel

    private let presentation: RegionSetupPresentation

    init(
        draft: PrimaryRegionDraft,
        usedThisYear: Set<Region> = [],
        presentation: RegionSetupPresentation = .settings,
    ) {
        self.init(presentation: presentation) {
            RegionPickerModel(draft: draft, usedThisYear: usedThisYear)
        }
    }

    private init(
        presentation: RegionSetupPresentation = .settings,
        makeModel: @escaping () -> RegionPickerModel,
    ) {
        self.presentation = presentation
        self.makeModel = makeModel
    }

    var body: some View {
        ObservableHostingView(makeModel) { model in
            switch presentation {
                case .settings:
                    RegionPickerContent(model: model).listStyle(.plain)
                case .onboarding:
                    OnboardingRegionPickerContent(model: model)
            }
        }
    }
}

private struct OnboardingRegionPickerContent: View {
    let model: RegionPickerModel
    @Environment(\.stylesheet) private var stylesheet

    var body: some View {
        VStack(spacing: stylesheet.spacing.medium) {
            Text(.onboardingRegionsTitle)
                .font(.headline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, stylesheet.onboarding.padding)
            RegionPickerContent(model: model).listStyle(.insetGrouped)
        }
    }
}

#if DEBUG
    extension RegionPickerView: SnapshotProviding {
        private static func selectedSnapshotModel(search: String = "") -> RegionPickerModel {
            let draft = PrimaryRegionDraft()
            draft.toggle(.california)
            draft.toggle(.ontario)
            let model = RegionPickerModel(draft: draft)
            model.searchText = search
            return model
        }

        private struct SearchSnapshot: View {
            var body: some View {
                NavigationStack {
                    RegionPickerView { selectedSnapshotModel(search: "ON") }
                        .navigationTitle(String(localized: .settingsRegionsManage))
                        .navigationBarTitleDisplayMode(.inline)
                }
            }
        }

        static var snapshots: [SnapshotCase] {
            // The system search toolbar needs an attached scene to render its glass.
            var phone = SnapshotConfiguration.Frame.iPhoneFullContent
            phone.scenePolicy = .retained
            return [
                whereSnapshot(
                    name: "AvailableRegions",
                    configurations: [
                        .init(device: phone),
                        .init(dynamicType: .accessibility5, device: phone),
                    ],
                ) {
                    NavigationStack {
                        RegionPickerView {
                            let model = selectedSnapshotModel()
                            model.draft[appearanceFor: .ontario].color = .green
                            model.draft[appearanceFor: .ontario].emoji = "🌲"
                            return model
                        }
                    }
                },
                whereSnapshot(
                    name: "Europe",
                    configurations: [
                        .init(device: phone),
                        .init(colorScheme: .dark, device: phone),
                    ],
                ) {
                    NavigationStack {
                        RegionPickerView {
                            let model = selectedSnapshotModel()
                            model.expandedCountries.insert(nil)
                            return model
                        }
                    }
                },
                whereSnapshot(
                    name: "Search",
                    configurations: [.init(device: phone)],
                    // The native clear button finishes appearing after the toolbar mounts.
                    settle: .settledAtLeast(minDuration: 1.0),
                ) {
                    SearchSnapshot()
                },
            ]
        }
    }
#endif

#if DEBUG
    #Preview { RegionPickerView.snapshotPreviews }

    #Preview("Empty") { RegionPickerEmptyPreview() }

    private struct RegionPickerEmptyPreview: View {
        var body: some View {
            NavigationStack {
                RegionPickerView(draft: PrimaryRegionDraft())
                    .navigationTitle(String(localized: .onboardingRegionsTitle))
            }
            .whereBroadwayRoot()
        }
    }
#endif

#if DEBUG
    extension RegionPickerView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData(RegionPickerView.self) { id, world in
            .init(
                id: id,
                title: "Region Picker",
                variants: [
                    WhereFlyoverData.hostedVariant(
                        id: "list",
                        title: "List",
                        world: world,
                    ) {
                        RegionPickerView(draft: PreviewSupport.primaryRegionDraft())
                    },
                ],
            )
        }
    }
#endif
