import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore
import WherePresentation

/// Settings drill-in for presentation choices: theme, Locations-card overlays
/// and alternate app icon.
struct AppearanceSettingsView: View {
    let report: YearReportModel
    let focus: SettingsFocus?
    let iconModel: AppIconModel

    @State private var showAppIcon = false
    @State private var estimatedTimeSettings: EstimatedTimeAndPlanningSettingsModel

    init(report: YearReportModel, focus: SettingsFocus? = nil, iconModel: AppIconModel) {
        self.report = report
        self.focus = focus
        self.iconModel = iconModel
        _estimatedTimeSettings = State(initialValue: EstimatedTimeAndPlanningSettingsModel(
            report: report,
        ))
    }

    var body: some View {
        @Bindable var estimatedTimeSettings = estimatedTimeSettings
        SettingsFocusScope(focus: focus) {
            Form {
                AppearanceThemeSection()

                AppearanceRecordedDotsSection(report: report)

                AppearanceForecastSection(estimatedTimeSettings: estimatedTimeSettings)

                AppearanceAppIconSection(showAppIcon: { showAppIcon = true })

                #if DEBUG
                    AppearanceDeveloperSection()
                #endif
            }
            .whereFormRoot()
        }
        .navigationTitle(String(localized: .settingsAppearanceGroup))
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAppIcon) {
            AppIconView(model: iconModel)
        }
        .alert(
            String(localized: .settingsAppearanceLocationForecastsDisableErrorTitle),
            isPresented: $estimatedTimeSettings.isShowingError,
            presenting: estimatedTimeSettings.presentedFailure,
        ) { _ in
            Button(String(localized: .commonOk), role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }
}

extension AppearanceSettingsView: SettingsSection {
    static var destination: SettingsDestination {
        .appearance
    }

    enum Item: SettingsItem {
        case theme
        case locationDots
        case locationForecasts
        case appIcon
        #if DEBUG
            case cardDesigner
            case rankingAnimation
        #endif

        var title: String {
            switch self {
                case .theme: String(localized: .settingsAppearanceThemeHeader)
                case .locationDots:
                    String(localized: .settingsAppearanceLocationDotsToggle)
                case .locationForecasts:
                    String(localized: .settingsAppearanceLocationForecastsToggle)
                case .appIcon: String(localized: .settingsAppIconLink)
                #if DEBUG

                    case .cardDesigner: String(localized: .cardDesignerTitle)
                    case .rankingAnimation: String(localized: .rankingAnimationTitle)
                #endif
            }
        }

        var keywords: [String] {
            switch self {
                case .theme:
                    WhereTheme.allCases.map(\.title)
                        + splitKeywords(String(localized: .settingsKeywordsTheme))
                case .locationDots:
                    splitKeywords(String(localized: .settingsKeywordsLocationDots))
                case .locationForecasts:
                    splitKeywords(String(localized: .settingsKeywordsLocationForecasts))
                case .appIcon: splitKeywords(String(localized: .settingsKeywordsAppIcon))
                #if DEBUG

                    case .cardDesigner:
                        splitKeywords(String(localized: .cardDesignerSettingsKeywords))
                    case .rankingAnimation:
                        splitKeywords(String(localized: .rankingAnimationSettingsKeywords))
                #endif
            }
        }
    }
}

private struct AppearanceAppIconButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(String(localized: .settingsAppIconLink), systemSymbol: .appBadge)
        }
        .tint(.primary)
        .settingsRow(AppearanceSettingsView.Item.appIcon)
    }
}

private struct AppearanceThemeSection: View {
    @Environment(WhereModel.self) private var model

    var body: some View {
        Section {
            WhereThemePicker(selection: model.theme) {
                model.selectTheme($0)
            }
            .settingsRow(AppearanceSettingsView.Item.theme)
        } header: {
            Text(.settingsAppearanceThemeHeader)
        } footer: {
            Text(.settingsAppearanceThemeFooter)
        }
    }
}

private struct AppearanceRecordedDotsSection: View {
    @Bindable var report: YearReportModel

    var body: some View {
        Section {
            Toggle(isOn: $report.showsRecordedLocationDots) {
                Label(
                    String(localized: .settingsAppearanceLocationDotsToggle),
                    systemSymbol: .mappinAndEllipse,
                )
            }
            .settingsRow(AppearanceSettingsView.Item.locationDots)
        } footer: {
            Text(String(localized: .settingsAppearanceLocationDotsFooter))
        }
    }
}

private struct AppearanceForecastSection: View {
    @Bindable var estimatedTimeSettings: EstimatedTimeAndPlanningSettingsModel

    var body: some View {
        Section {
            Toggle(isOn: $estimatedTimeSettings.isEnabled) {
                HStack {
                    Label(
                        String(localized: .settingsAppearanceLocationForecastsToggle),
                        systemSymbol: .chartLineUptrendXyaxis,
                    )
                    if estimatedTimeSettings.isUpdating {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
            }
            .disabled(estimatedTimeSettings.isUpdating)
            .settingsRow(AppearanceSettingsView.Item.locationForecasts)
        } footer: {
            Text(String(localized: .settingsAppearanceLocationForecastsFooter))
        }
    }
}

private struct AppearanceAppIconSection: View {
    let showAppIcon: () -> Void

    var body: some View {
        Section {
            // A sheet (not a push) so the icon picker's Done/commit point
            // is explicit, matching the app's other editor flows.
            AppearanceAppIconButton(action: showAppIcon)
        } footer: {
            Text(String(localized: .settingsAppIconFooter))
        }
    }
}

#if DEBUG
    extension AppearanceSettingsView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            let cache = PreviewSupport.snapshotArtworkCache
            for theme in WhereTheme.allCases where theme != .standard {
                whereSnapshot(
                    name: "\(theme.snapshotReferenceGroup!.rawValue.capitalized)Selected",
                    configurations: .fullContentPhoneLightDark,
                    theme: theme,
                    measurementReadiness: .immediate,
                    prepareForCapture: {
                        await PreviewSupport.loadCardArtwork(for: [.california], cache: cache)
                    },
                ) {
                    let model = PreviewSupport.loadedModel()
                    model.previewTheme(theme)
                    return NavigationStack {
                        AppearanceSettingsView(
                            report: PreviewSupport.loadedYearReportModel(),
                            iconModel: .preview(),
                        )
                    }
                    .environment(model)
                    .environment(\.cardDesignerModel, CardDesignerModel(configuration: .standard))
                    .environment(\.regionOutlinePathCache, cache)
                }
            }
            whereSnapshot(
                name: "Default",
                configurations: .fullContentPhoneLightDarkWithAX5AndAnnotations + [
                    SnapshotConfiguration(contrast: .increased, device: .iPhoneFullContent),
                    SnapshotConfiguration(device: .iPadFullContent),
                    SnapshotConfiguration(device: .iPadFullContent, snapshotType: .accessibility),
                ],
                measurementReadiness: .immediate,
                // Native navigation adapts when the Form reaches its full height.
                // Reparse accessibility after that preparation pass, as About does.
                settle: .settledAtLeast(minDuration: 1.5),
                prepareForCapture: {
                    await PreviewSupport.loadCardArtwork(for: [.california], cache: cache)
                },
            ) {
                NavigationStack {
                    AppearanceSettingsView(
                        report: PreviewSupport.loadedYearReportModel(),
                        iconModel: .preview(),
                    )
                }
                .environment(PreviewSupport.loadedModel())
                .environment(
                    \.cardDesignerModel,
                    CardDesignerModel(configuration: .standard),
                )
                .environment(\.regionOutlinePathCache, cache)
            }
        }
    }

    #Preview {
        AppearanceSettingsView.snapshotPreviews
    }
#endif

#if DEBUG
    extension AppearanceSettingsView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData.hosted(
            AppearanceSettingsView.self,
            title: "Appearance Settings",
            routes: [
                .modal(to: AppIconView.flyoverID),
                .push(to: CardDesignerStudioView.flyoverID),
                .push(to: RankingAnimationLabView.flyoverID),
            ],
        ) { world in
            AppearanceSettingsView(report: world.report, iconModel: .preview())
        }
    }
#endif
