import Foundation
import MrReviewCore
@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct ReviewToastsTests {
    @Test func identicalMarksHaveIndependentUndoAndExpiration() throws {
        let notices = ReviewToasts()
        var target = 0
        notices.show("Marked", action: "Undo") { target = 1 }
        let first = try #require(notices.current?.id)
        notices.show("Marked", action: "Undo") { target = 2 }
        let second = try #require(notices.current?.id)
        notices.dismiss(first)
        notices.perform(first)
        #expect(notices.current?.id == second)
        #expect(target == 0)
        notices.perform(second)
        #expect(target == 2)
        #expect(notices.current == nil)
    }

    @Test func repeatedCopyCoalescesAndCannotInvokeOldAction() throws {
        let notices = ReviewToasts()
        notices.show("Marked", action: "Undo") { Issue.record("Superseded action ran") }
        let old = try #require(notices.current?.id)
        notices.show("Link copied")
        let shown = try #require(notices.current?.id)
        notices.show("Link copied")
        notices.perform(old)
        #expect(notices.current?.id == shown)
        #expect(notices.current?.action == nil)
    }

    @Test func onlyNetworkFailuresOfferOfflineRecovery() {
        #expect(ReviewSession.Connection.interrupted(URLError(.cannotConnectToHost)).isOffline)
        #expect(!ReviewSession.Connection.interrupted(URLError(.cancelled)).isOffline)
        #expect(!ReviewSession.Connection.interrupted(URLError(.serverCertificateUntrusted))
            .isOffline)
        #expect(!ReviewSession.Connection.interrupted(ReviewClientError.server(403)).isOffline)
        #expect(!ReviewSession.Connection.interrupted(ReviewClientError.rejected).isOffline)
    }

    @Test func savedCopyDetailsKeepRetrySeparateAtLargeTextSizes() async throws {
        var retries = 0
        let host = UIHostingController(rootView: OfflineToast(
            context: .pull(saved: .distantPast, discussion: true),
            pending: 2,
            retry: { retries += 1 },
        )
        .frame(width: 320)
        .reviewRoot()
        .dynamicTypeSize(.accessibility2))
        try await show(host) { _ in
            let window = try #require(host.view.window)
            try await activateHostedButton("Saved copy details", in: host.view) {
                $0.contains("Reading a saved copy")
            }
            try await waitForHostedState("Confirm the pending progress count", in: window) {
                hostedAccessibilityObjects(in: window).contains {
                    $0.accessibilityLabel?.contains("Progress changes waiting to sync") == true
                }
            }
            #expect(retries == 0)
            try await activateHostedButton("Retry connection", in: window) {
                $0.contains("Retry connection")
            }
            try await waitForAsync { retries == 1 }
        }
    }

    @Test func temporaryConfirmationRestoresOneRetryAndUsesTheCurrentConnection() async throws {
        let notices = ReviewToasts()
        var retries = 0
        let host = UIHostingController(rootView: ReviewBottomBar()
            .environment(\.reviewToasts, notices)
            .environment(\.offlineToast, OfflineToast(
                context: .pull(saved: nil, discussion: false),
                retry: { retries += 1 },
            ))
            .frame(width: 320)
            .reviewRoot())
        try await show(host) { _ in
            let window = try #require(host.view.window)
            @MainActor func hasButton(_ title: String) -> Bool {
                hostedAccessibilityObjects(in: host.view).contains {
                    $0.accessibilityTraits.contains(.button) &&
                        $0.accessibilityLabel?.contains(title) == true &&
                        $0.accessibilityFrame.intersects(window.bounds)
                }
            }
            try await waitForAsync { hasButton("Retry") }
            notices.show("File marked reviewed", action: "Undo") {}
            try await waitForAsync { hasButton("Undo") && !hasButton("Retry") }
            try notices.dismiss(#require(notices.current?.id))
            try await activateHostedButton("Retry connection", in: window) { $0.contains("Retry") }
            try await waitForAsync { retries == 1 }
        }
    }
}
