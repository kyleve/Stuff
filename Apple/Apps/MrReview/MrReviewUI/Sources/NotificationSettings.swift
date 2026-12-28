import MrReviewCore
import OSLog
import SwiftUI

@MainActor @Observable
final class NotificationPreferences {
    private let session: ReviewSession
    private(set) var working = false
    private var problem: (any Error)?

    var issue: String? {
        session.notificationIssue ?? problem.map(explanation)
    }

    init(session: ReviewSession) {
        self.session = session
    }

    var enabled: Bool {
        get { session.notificationsEnabled }
        set {
            guard !working, newValue != enabled else { return }
            working = true
            Task {
                defer { working = false }
                do {
                    try await session.enableNotifications(newValue)
                    problem = nil
                } catch {
                    Logger(subsystem: "com.stuff.mrreview", category: "settings")
                        .error("Could not change inbox notifications.")
                    problem = error
                }
            }
        }
    }
}

struct NotificationSettings: View {
    @State private var preferences: NotificationPreferences

    init(session: ReviewSession) {
        _preferences = State(initialValue: NotificationPreferences(session: session))
    }

    var body: some View {
        @Bindable var preferences = preferences
        Form {
            Section {
                Toggle("Notifications on this device", isOn: $preferences.enabled)
                    .disabled(preferences.working)
            } footer: {
                Text(
                    "Get alerts for direct replies, decisions, failures and due reminders. Routine pushes stay quiet.",
                )
            }
            if let issue = preferences.issue {
                Text(verbatim: issue)
            }
            Section {
                Text(
                    "New activity may wait for the next refresh if the app is closed or offline. A scheduled reminder can still arrive before this device learns it was cleared.",
                )
            }
        }
        .navigationTitle("Notifications")
        .navigationBarTitleDisplayMode(.inline)
    }
}
