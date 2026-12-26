import SwiftUI

struct ArrivalNotificationsSection: View {
    @Bindable var reminders: RemindersSettingsModel
    let openSettings: () -> Void

    var body: some View {
        Section {
            NotificationOptionToggle(
                isOn: $reminders.arrivalNotificationsEnabled,
                title: .settingsArrivalNotificationsTitle,
                symbol: .sparkles,
                item: .arrivalNotifications,
            )
            .disabled(reminders.welcomeScope == .none)
            if reminders.welcomeScope != .none, reminders.arrivalNotificationsEnabled,
               !reminders.notificationsAuthorized
            {
                OpenNotificationSettingsButton(openSettings: openSettings)
            }
        } footer: {
            Text(footer)
        }
    }

    private var footer: LocalizedStringResource {
        if reminders.welcomeScope == .none {
            return .settingsArrivalNotificationsNone
        }
        if reminders.arrivalNotificationsEnabled,
           !reminders.notificationsAuthorized
        {
            return .settingsArrivalNotificationsDenied
        }
        return .settingsArrivalNotificationsFooter
    }
}

#if DEBUG
    #Preview { AlertsSettingsView.snapshotPreviews }
#endif
