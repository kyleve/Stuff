import Foundation
import RegionKit
import Synchronization
import UserNotifications

/// The host supplies positive evidence of a background scene or a headless location launch.
/// A background period ends when the user opens Where, even if it backgrounds again during
/// an outstanding permission check.
public final class RegionArrivalNotificationActivity: Sendable {
    public enum Phase: Sendable {
        case active
        case inactive
        case background
        case locationWake

        fileprivate var allowsDelivery: Bool {
            self == .background || self == .locationWake
        }
    }

    private let state = Mutex((eligible: false, period: UInt64(0)))

    public init() {}

    public func update(_ phase: Phase) {
        state.withLock { state in
            if phase.allowsDelivery != state.eligible {
                state.eligible = phase.allowsDelivery
                state.period += 1
            }
        }
    }

    public var allowsDelivery: Bool {
        deliveryPeriod != nil
    }

    var deliveryPeriod: UInt64? {
        state.withLock { $0.eligible ? $0.period : nil }
    }
}

/// Arrival delivery reads permission silently. The shared Settings authorization flow owns
/// explicit user prompts.
public protocol RegionArrivalNotificationScheduling: Sendable {
    func isAuthorized() async -> Bool
    func postWelcome(_ arrival: RegionArrival) async throws
}

public struct NoopRegionArrivalScheduler: RegionArrivalNotificationScheduling {
    public init() {}

    public func isAuthorized() async -> Bool {
        false
    }

    public func postWelcome(_: RegionArrival) async throws {}
}

public struct UserNotificationRegionArrivalScheduler: RegionArrivalNotificationScheduling {
    private static let prefix = "com.stuff.where.arrival."
    private let center: any NotificationReminderCenter & Sendable

    public init() {
        center = UNUserNotificationCenterAdapter(center: .current())
    }

    init(notificationCenter: any NotificationReminderCenter & Sendable) {
        center = notificationCenter
    }

    public static func identifier(for id: RegionArrival.ID) -> String {
        prefix + id.rawValue.uuidString.lowercased()
    }

    public static func isArrival(identifier: String) -> Bool {
        guard identifier.hasPrefix(prefix) else { return false }
        return UUID(uuidString: String(identifier.dropFirst(prefix.count))) != nil
    }

    public func isAuthorized() async -> Bool {
        switch await center.authorizationStatus() {
            case .authorized, .provisional, .ephemeral: true
            case .notDetermined, .denied: false
            @unknown default: false
        }
    }

    public func postWelcome(_ arrival: RegionArrival) async throws {
        let content = UNMutableNotificationContent()
        content.title = String(localized: .arrivalNotificationTitle(arrival.region.localizedName))
        content.sound = .default
        try await center.add(UNNotificationRequest(
            identifier: Self.identifier(for: arrival.id),
            content: content,
            trigger: nil,
        ))
    }
}
