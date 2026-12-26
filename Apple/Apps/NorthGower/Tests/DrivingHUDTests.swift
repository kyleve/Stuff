import Foundation
@testable import NorthGower
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct DrivingHUDTests {
    @Test func theMountedThrottleFollowsKeyboardResetAndReleasesWhenRemoved() async throws {
        let files = try sceneFiles()
        let date = Date(timeIntervalSince1970: 1_782_060_060)
        let session = try DriveSession(map: files.drivingMap(), date: date, folder: files.folder)
        session.firstFrame()
        let host =
            UIHostingController(rootView: AnyView(Pedals(session: session, width: 364).gameRoot()))
        // This bundle runs inside North Gower. Its own window avoids replacing
        // the app's scene or relying on the shared StuffTestHost window.
        let scene = try #require(UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = host
        window.isHidden = false
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }
        func accelerator(in view: UIView) -> HoldControl? {
            if let button = view as? HoldControl,
               button.accessibilityLabel == String(localized: DrivingControl.throttle.title)
            {
                return button
            }
            for child in view.subviews {
                if let button = accelerator(in: child) {
                    return button
                }
            }
            return nil
        }
        try await waitForAsync { accelerator(in: host.view) != nil }
        let button = try #require(accelerator(in: host.view))
        #expect(button.accessibilityActivate())
        #expect(session.fingerDown(.throttle))
        session.press(.keyboardR, date: date)
        try await waitForAsync { !button.isSelected }
        #expect(!session.fingerDown(.throttle))
        #expect(button.accessibilityActivate())
        #expect(session.fingerDown(.throttle))
        host.rootView = AnyView(EmptyView())
        try await waitForAsync { !session.fingerDown(.throttle) }
    }
}
