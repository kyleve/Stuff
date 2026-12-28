@testable import MrReviewUI
import SwiftUI
import TestHostSupport
import Testing
import UIKit

@MainActor
struct ReviewSceneContentTests {
    @Observable @MainActor
    final class Scenes {
        var first: UUID?
        var second: UUID?
        var firstMounts: [UUID] = []
        var secondMounts: [UUID] = []
    }

    @Test func emptyScenesRemainDistinctAndRecoverTheSameReader() async throws {
        @Bindable var scenes = Scenes()
        let host = UIHostingController(rootView: VStack {
            ReviewSceneContent($scenes.first, fallback: UUID()) { id in
                Color.clear.onAppear { scenes.firstMounts.append(id) }
            }
            ReviewSceneContent($scenes.second, fallback: UUID()) { id in
                Color.clear.onAppear { scenes.secondMounts.append(id) }
            }
        })
        try await show(host) { _ in
            try await waitForAsync { scenes.first != nil && scenes.second != nil }
            let first = try #require(scenes.first)
            let second = try #require(scenes.second)
            #expect(first != second)
            scenes.first = nil
            try await waitForAsync { scenes.first != nil }
            #expect(scenes.first == first)
            #expect(scenes.second == second)
            #expect(scenes.firstMounts == [first])
            #expect(scenes.secondMounts == [second])
        }
    }

    @Test func restoredAndDeliveredValuesTakePrecedenceOverTheFallback() async throws {
        @Bindable var scenes = Scenes()
        let restored = UUID()
        let delivered = UUID()
        scenes.first = restored
        let host = UIHostingController(rootView: ReviewSceneContent(
            $scenes.first,
            fallback: UUID(),
        ) { id in
            Color.clear.onAppear { scenes.firstMounts.append(id) }
        })
        try await show(host) { _ in
            try await waitForAsync { scenes.firstMounts == [restored] }
            #expect(scenes.first == restored)
            scenes.first = delivered
            try await waitForAsync { scenes.firstMounts.last == delivered }
            scenes.first = nil
            try await waitForAsync { scenes.first != nil }
            #expect(scenes.first == delivered)
            #expect(scenes.firstMounts == [restored, delivered])
        }
    }
}
