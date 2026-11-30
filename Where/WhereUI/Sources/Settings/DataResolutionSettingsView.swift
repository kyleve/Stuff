import SnapshotKit
import SwiftUI
import WhereCore

struct DataResolutionSettingsView: View {
    @Bindable var report: YearReportModel
    var focus: SettingsFocus?

    var body: some View {
        SettingsFocusScope(focus: focus) {
            Form {
                DriftThresholdSection(threshold: $report.driftThreshold)
                FindIssuesSection(
                    report: report,
                    scope: .init(year: report.selectedYear, threshold: report.driftThreshold),
                )
            }
            .whereFormRoot()
        }
        .navigationTitle(String(localized: .settingsResolutionHeader))
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct DriftThresholdSection: View {
    @Binding var threshold: DriftThreshold

    var body: some View {
        Section {
            Picker(String(localized: .settingsResolutionThreshold), selection: $threshold) {
                ForEach(DriftThreshold.allCases, id: \.self) { threshold in
                    Text(WhereFormat.driftThresholdLabel(kilometers: threshold.rawValue / 1000))
                        .tag(threshold)
                }
            }
            .settingsRow(DataResolutionSettingsView.Item.driftThreshold)
        } footer: {
            Text(String(localized: .settingsResolutionFooter))
        }
    }
}

extension DataResolutionSettingsView: SettingsSection {
    static var destination: SettingsDestination {
        .dataResolution
    }

    enum Item: SettingsItem {
        case driftThreshold
        case findIssues

        var title: String {
            switch self {
                case .driftThreshold: String(localized: .settingsResolutionThreshold)
                case .findIssues: String(localized: .settingsFindIssues)
            }
        }

        var keywords: [String] {
            switch self {
                case .driftThreshold: splitKeywords(
                        String(localized: .settingsKeywordsDataResolution),
                    )
                case .findIssues: splitKeywords(String(localized: .settingsKeywordsFindIssues))
            }
        }
    }
}

#if DEBUG
    extension DataResolutionSettingsView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            whereSnapshot(
                name: "Default",
                configurations: .fullContentPhoneLightDarkWithAX5AndAnnotations,
            ) {
                NavigationStack {
                    DataResolutionSettingsView(report: PreviewSupport.loadedYearReportModel())
                }
            }
        }
    }

    #Preview { DataResolutionSettingsView.snapshotPreviews }

    extension DataResolutionSettingsView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData.hosted(
            DataResolutionSettingsView.self,
            title: "Data resolution",
        ) { world in
            DataResolutionSettingsView(report: world.report)
        }
    }
#endif
