import SwiftUI
import TestHostSupport
import Testing
@testable import WhereUI

@MainActor
struct OnboardingWelcomePresentationTests {
    @Test func warmsContentButStartsTheHoldOnlyWhenReadyAndVisible() async throws {
        let support = OnboardingWelcomePresentationTestSupport()
        support.model.present()
        try await show(UIHostingController(rootView: OnboardingWelcomePresentationTestSupport
                .Root(support: support)))
        { _ in
            try await waitForAsync {
                support.contentAppeared && support.renderedDestination == .preparing
            }
            #expect(support.model.phase == .waiting)

            support.visible = false
            support.destination = .ready
            try await waitForAsync { support.renderedDestination == .ready }
            #expect(support.model.phase == .waiting)

            support.visible = true
            try await waitForAsync {
                if case .holding = support.model.phase {
                    true
                } else {
                    false
                }
            }
            support.visible = false
            try await waitForAsync { support.model.phase == .waiting }
            #expect(support.revealCount == 0)
        }
    }

    @Test func dismissesOnlyAfterTheHoldAndRevealAnimationComplete() async throws {
        let support = OnboardingWelcomePresentationTestSupport()
        support.destination = .ready
        support.model.present()
        try await show(UIHostingController(rootView: OnboardingWelcomePresentationTestSupport
                .Root(support: support)))
        { host in
            host.view.window?.layer.speed = 1
            try await waitForAsync {
                if case .holding = support.model.phase {
                    true
                } else {
                    false
                }
            }
            #expect(support.revealCount == 0)
            try await waitForAsync {
                if case .revealing = support.model.phase {
                    true
                } else {
                    false
                }
            }
            #expect(support.model.isPresented)
            #expect(support.revealCount == 0)
            try await waitForAsync { support.revealCount == 1 }
            #expect(!support.model.isPresented)
        }
    }

    @Test func aLaunchFailureRemovesTheCoverWithoutDismissingTheFailure() async throws {
        let support = OnboardingWelcomePresentationTestSupport()
        support.destination = .ready
        support.model.present()
        try await show(UIHostingController(rootView: OnboardingWelcomePresentationTestSupport
                .Root(support: support)))
        { _ in
            try await waitForAsync {
                if case .holding = support.model.phase {
                    true
                } else {
                    false
                }
            }
            support.destination = .failed
            try await waitForAsync { !support.model.isPresented }
            #expect(support.revealCount == 0)
        }
    }

    @Test func interruptingARevealRestartsItWhenTheSceneReturns() async throws {
        let support = OnboardingWelcomePresentationTestSupport()
        support.destination = .ready
        support.model.present()
        let root = OnboardingWelcomePresentationTestSupport.Root(support: support)
        try await show(UIHostingController(rootView: root)) { host in
            host.view.window?.layer.speed = 1
            try await waitForAsync {
                if case .revealing = support.model.phase {
                    true
                } else {
                    false
                }
            }
            support.visible = false
            try await waitForAsync { support.model.phase == .waiting }
            #expect(support.revealCount == 0)

            support.visible = true
            try await waitForAsync {
                if case .holding = support.model.phase {
                    true
                } else {
                    false
                }
            }
            #expect(support.revealCount == 0)
            try await waitForAsync { !support.model.isPresented }
            #expect(support.revealCount == 1)
        }
    }
}
