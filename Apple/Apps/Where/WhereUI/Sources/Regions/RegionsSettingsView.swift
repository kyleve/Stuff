import PeriscopeCore
import RegionKit
import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

/// Settings screen for editing primary regions after onboarding. It opens on
/// the current regions, lets one region's appearance be edited at a time, and
/// keeps add/remove work behind a separate route to the shared picker.
struct RegionsSettingsView: View {
    /// Regions with days in the selected year, so the picker can surface a
    /// "used this year" group. Passed by `SettingsView` from the report.
    let report: YearReportModel
    var focus: SettingsFocus?
    var usedThisYear: Set<Region> = []

    @Environment(\.dismiss) private var dismiss

    /// The shared membership and appearance draft, built once the current picks load.
    @State private var draft: RegionsSettingsDraft?
    @State private var isSaving = false
    @State private var saveError = SaveErrorAlertState()

    enum Destination: Hashable {
        case appearance(Region)
        case manage
    }

    private static let logger = WhereLog.session(RegionsSettingsViewLog.self)

    var body: some View {
        @Bindable var saveError = saveError

        // Presented as a sheet from Settings, so it owns its navigation stack and
        // explicit Cancel/Done points — making the commit boundary clear.
        NavigationStack {
            Group {
                if let draft {
                    SettingsFocusScope(focus: focus) {
                        RegionsSettingsOverview(draft: draft, isSaving: isSaving) { save(draft) }
                    }
                    .navigationDestination(for: Destination.self) {
                        RegionSettingsDestination(
                            destination: $0,
                            draft: draft.regions,
                            usedThisYear: usedThisYear,
                        )
                        .whereScreenBoundary()
                    }
                } else {
                    RegionsSettingsLoading()
                }
            }
        }
        .task { await loadIfNeeded() }
        .interactiveDismissDisabled(isSaving)
        .alert(
            String(localized: .settingsRegionsSaveErrorTitle),
            isPresented: $saveError.isPresented,
        ) {
            Button(String(localized: .commonOk), role: .cancel) {}
        } message: {
            if let message = saveError.message {
                Text(message)
            }
        }
        // Log View Mode: reveal an inspect badge for the region-editor events. A
        // no-op in release.
        .debugLogInspectable(WhereLog.session(RegionsSettingsViewLog.self))
    }

    private func loadIfNeeded() async {
        guard draft == nil else { return }
        let existing: [PrimaryRegion]?
        do {
            existing = try await report.services.primaryRegions()
        } catch {
            Self.logger.primaryRegionsLoadFailed(error: .restricted(.errorDetails, error))
            existing = nil
        }
        guard !Task.isCancelled else { return }
        draft = RegionsSettingsDraft(
            existing: existing,
            welcomeScope: report.preferences.regionWelcomeScope,
        )
    }

    private func save(_ draft: RegionsSettingsDraft) {
        guard !isSaving else { return }
        saveError.message = nil
        isSaving = true
        Task {
            do {
                try await draft.save(using: report)
                dismiss()
            } catch {
                Self.logger.primaryRegionsSaveFailed(
                    error: .restricted(.errorDetails, error),
                )
                saveError.message = error.localizedDescription
                isSaving = false
            }
        }
    }
}

private struct RegionsSettingsLoading: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ProgressView()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .navigationTitle(String(localized: .settingsRegionsSection))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(String(localized: .commonCancel)) { dismiss() }
                }
            }
    }
}

private struct RegionSettingsDestination: View {
    let destination: RegionsSettingsView.Destination
    @Bindable var draft: PrimaryRegionDraft
    let usedThisYear: Set<Region>

    var body: some View {
        switch destination {
            case let .appearance(region):
                RegionAppearanceEditor(region: region, appearance: $draft[appearanceFor: region])
                    .navigationTitle(region.localizedName)
                    .navigationBarTitleDisplayMode(.inline)
            case .manage:
                RegionPickerView(draft: draft, usedThisYear: usedThisYear)
                    .navigationTitle(String(localized: .settingsRegionsManage))
                    .navigationBarTitleDisplayMode(.inline)
        }
    }
}

extension RegionsSettingsView: SettingsSection {
    static var destination: SettingsDestination {
        .regions
    }

    enum Item: SettingsItem {
        case regions
        case welcome
        #if DEBUG
            case resetWelcome
        #endif

        var title: String {
            switch self {
                case .regions: String(localized: .settingsRegionsSection)
                case .welcome: String(localized: .settingsRegionsWelcomeTitle)
                #if DEBUG
                    case .resetWelcome: String(localized: .settingsRegionsWelcomeResetTitle)
                #endif
            }
        }

        var keywords: [String] {
            switch self {
                case .regions: splitKeywords(String(localized: .settingsKeywordsRegions))
                case .welcome: splitKeywords(String(localized: .settingsKeywordsLocationWelcome))
                #if DEBUG
                    case .resetWelcome: splitKeywords(
                            String(localized: .settingsKeywordsLocationWelcome),
                        )
                #endif
            }
        }
    }
}

#if DEBUG
    extension RegionsSettingsView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            whereSnapshot(
                name: "Overview",
                configurations: .fullContentPhoneLightDarkWithAX5AndAnnotations + [
                    SnapshotConfiguration(contrast: .increased, device: .iPhoneFullContent),
                    SnapshotConfiguration(device: .iPadFullContent),
                ],
            ) {
                RegionsSettingsView(report: PreviewSupport.loadedYearReportModel())
            }
        }
    }

    #Preview {
        RegionsSettingsView.snapshotPreviews
    }
#endif

#if DEBUG
    extension RegionsSettingsView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData.hosted(
            RegionsSettingsView.self,
            title: "Regions",
        ) { world in
            RegionsSettingsView(
                report: world.report,
                usedThisYear: Set(
                    world.report.report.map { Array($0.totals.keys) } ?? [],
                ),
            )
        }
    }
#endif
