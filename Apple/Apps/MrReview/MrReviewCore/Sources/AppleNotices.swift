import Foundation
import UserNotifications
#if canImport(UIKit)
    import UIKit
#endif

@MainActor protocol NoticeCenter: AnyObject {
    func authorized(request: Bool) async throws -> Bool
    func inventory() async -> NoticeInventory
    func schedule(_ notice: LocalNotice) async throws
    func remove(_ ids: Set<String>)
    func clear()
}

@MainActor final class AppleNotices: NoticeCenter {
    private let center = UNUserNotificationCenter.current()
    private let receiver = NoticeReceiver()

    func install() {
        center.delegate = receiver
        for name in [NSNotification.Name.NSSystemClockDidChange, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.addObserver(
                receiver,
                selector: #selector(NoticeReceiver.clockChanged),
                name: name,
                object: nil,
            )
        }
    }

    func authorized(request: Bool) async throws -> Bool {
        if request {
            return try await center.requestAuthorization(options: [.alert, .sound])
        }
        return await Self.permission()
    }

    @concurrent private static func permission() async -> Bool {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
            case .authorized, .provisional, .ephemeral: true
            case .denied, .notDetermined: false
            @unknown default: false
        }
    }

    func inventory() async -> NoticeInventory {
        await Self.read()
    }

    @concurrent private static func read() async -> NoticeInventory {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests().map(\.identifier)
        let delivered = await center.deliveredNotifications().map(\.request.identifier)
        return NoticeInventory(pending: Set(pending), delivered: Set(delivered))
    }

    func schedule(_ notice: LocalNotice) async throws {
        try await center.add(Self.request(notice))
    }

    static func request(_ notice: LocalNotice) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = "Mr Review"
        content.body = "Open your inbox to check for updates."
        content.sound = .default
        let trigger = notice.due.map { due in
            // A local wall-clock trigger would move when the owner travels.
            let absolute = Date(timeIntervalSince1970: due.timeIntervalSince1970.rounded(.up))
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = .gmt
            let parts = calendar.dateComponents(
                [.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second],
                from: absolute,
            )
            return UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        }
        return UNNotificationRequest(identifier: notice.id, content: content, trigger: trigger)
    }

    func remove(_ ids: Set<String>) {
        guard !ids.isEmpty else { return }
        center.removePendingNotificationRequests(withIdentifiers: Array(ids))
        center.removeDeliveredNotifications(withIdentifiers: Array(ids))
    }

    func clear() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }
}

/// Install this delegate before the regular runtime starts opening the store.
/// A launch from a notification can arrive before the session has a grant.
private final class NoticeReceiver: NSObject, UNUserNotificationCenterDelegate {
    @objc func clockChanged(_: Notification) {
        Task { @MainActor in ReviewNotices.live.refresh() }
    }

    func userNotificationCenter(
        _: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
    ) async {
        guard response.actionIdentifier == UNNotificationDefaultActionIdentifier else { return }
        let id = response.notification.request.identifier
        #if canImport(UIKit)
            let scene = response.targetScene
            await ReviewNotices.live.open(id, sceneID: scene?.session.persistentIdentifier)
        #else
            await ReviewNotices.live.open(id)
        #endif
    }

    func userNotificationCenter(
        _: UNUserNotificationCenter,
        willPresent _: UNNotification,
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
