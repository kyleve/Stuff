import SFSafeSymbols
import SnapshotKit
import SwiftUI
import WhereCore

/// Settings for notifications scheduled on this installation.
struct AlertsSettingsDestination: View {
    let session: WhereSession
    var focus: SettingsFocus?

    var body: some View {
        ObservableHostingView {
            RemindersSettingsModel(session: session)
        } content: { reminders in
            AlertsSettingsView(reminders: reminders, focus: focus)
        }
    }
}

struct AlertsSettingsView: View {
    let reminders: RemindersSettingsModel
    var focus: SettingsFocus?

    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        SettingsFocusScope(focus: focus) {
            Form {
                DailyReminderSection(reminders: reminders, openSettings: openNotificationSettings)
                DailySummarySection(reminders: reminders, openSettings: openNotificationSettings)
                IssueAlertsSection(reminders: reminders, openSettings: openNotificationSettings)
                ArrivalNotificationsSection(
                    reminders: reminders,
                    openSettings: openNotificationSettings,
                )
            }
            .whereFormRoot()
        }
        .navigationTitle(String(localized: .settingsAlertsGroup))
        .navigationBarTitleDisplayMode(.inline)
        .task { await reminders.observeWelcomeScope() }
        .task(id: scenePhase == .active ? reminders.authorizationRefreshTrigger : nil) {
            guard scenePhase != .background else { return }
            await reminders.refreshNotificationAuthorization()
        }
    }

    private func openNotificationSettings() {
        openSystemSettings(openURL)
    }
}

extension AlertsSettingsView: SettingsSection {
    static var destination: SettingsDestination {
        .alerts
    }

    enum Item: SettingsItem {
        case dailyReminder
        case dailySummary
        case issueAlerts
        case arrivalNotifications

        var title: String {
            switch self {
                case .dailyReminder: String(localized: .settingsRemindersToggle)
                case .dailySummary: String(localized: .settingsSummaryToggle)
                case .issueAlerts: String(localized: .settingsIssueAlertsToggle)
                case .arrivalNotifications: String(localized: .settingsArrivalNotificationsTitle)
            }
        }

        var keywords: [String] {
            switch self {
                case .dailyReminder: splitKeywords(String(localized: .settingsKeywordsReminder))
                case .dailySummary: splitKeywords(String(localized: .settingsKeywordsSummary))
                case .issueAlerts: splitKeywords(String(localized: .settingsKeywordsIssueAlerts))
                case .arrivalNotifications: splitKeywords(
                        String(localized: .settingsKeywordsArrivalNotifications),
                    )
            }
        }
    }
}

private struct IssueAlertsSection: View {
    @Bindable var reminders: RemindersSettingsModel
    let openSettings: () -> Void

    var body: some View {
        Section {
            NotificationOptionToggle(
                isOn: $reminders.issueAlertsEnabled,
                title: .settingsIssueAlertsToggle,
                symbol: .checklistChecked,
                item: .issueAlerts,
            )

            if reminders.issueAlertsEnabled, !reminders.notificationsAuthorized {
                OpenNotificationSettingsButton(openSettings: openSettings)
            }
        } header: {
            Text(String(localized: .settingsIssueAlertsHeader))
        } footer: {
            Text(issueAlertsFooter)
        }
    }

    private var issueAlertsFooter: String {
        if reminders.issueAlertsEnabled, !reminders.notificationsAuthorized {
            return String(localized: .settingsIssueAlertsDeniedFooter)
        }
        return String(localized: .settingsIssueAlertsFooter)
    }
}

struct OpenNotificationSettingsButton: View {
    let openSettings: () -> Void

    var body: some View {
        Button {
            openSettings()
        } label: {
            Label(
                String(localized: .settingsRemindersOpenSettings),
                systemSymbol: .bellSlash,
            )
        }
    }
}

struct NotificationOptionToggle: View {
    @Binding var isOn: Bool
    let title: LocalizedStringResource
    let symbol: SFSymbol
    let item: AlertsSettingsView.Item

    var body: some View {
        Toggle(isOn: $isOn) {
            Label(String(localized: title), systemSymbol: symbol)
        }
        .settingsRow(item)
    }
}

#if DEBUG
    extension AlertsSettingsView: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            whereSnapshot(
                name: "Default",
                configurations: .fullContentPhoneLightDarkWithAX5AndAnnotations,
            ) {
                NavigationStack {
                    AlertsSettingsView(reminders: PreviewSupport.remindersSettingsModel())
                }
            }
            whereSnapshot(
                name: "ArrivalsSilenced",
                configurations: [
                    SnapshotConfiguration(device: .iPhoneFullContent),
                    SnapshotConfiguration(device: .iPhoneFullContent, snapshotType: .accessibility),
                ],
            ) {
                let session = PreviewSupport.loadedSession()
                session.preferences.regionWelcomeScope = .none
                session.preferences.arrivalNotificationsEnabled = true
                return NavigationStack {
                    AlertsSettingsView(reminders: RemindersSettingsModel(session: session))
                }
            }
        }
    }

    #Preview { AlertsSettingsView.snapshotPreviews }
#endif

#if DEBUG
    extension AlertsSettingsView: WhereFlyoverProviding {
        static let flyoverData = WhereFlyoverData.hosted(
            AlertsSettingsView.self,
            title: "Alerts Settings",
        ) { world in
            AlertsSettingsDestination(session: world.session)
        }
    }
#endif
