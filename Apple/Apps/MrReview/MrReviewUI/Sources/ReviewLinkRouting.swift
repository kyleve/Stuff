import Combine
import MrReviewCore
import SwiftUI
import UIKit

extension EnvironmentValues {
    @Entry var windowLocation: WindowLocation?
}

struct ShowingReview: ViewModifier {
    let generation: UUID
    let awaitingTarget: @MainActor () -> Bool
    let hideDiscussion: @MainActor () -> (@MainActor () -> Void)?
    let read: @MainActor () -> ReviewLink
    var onRead: (@MainActor () async -> Void)?
    @Environment(\.reviewActive) private var reviewActive
    @Environment(\.isEnabled) private var enabled
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.windowLocation) private var location
    @State private var token = UUID()
    @State private var restoreDiscussion: (@MainActor () -> Void)?

    func body(content: Content) -> some View {
        let readable = reviewActive && enabled && onRead != nil && scenePhase == .active &&
            !awaitingTarget()
        content.onAppear {
            restoreDiscussion?()
            restoreDiscussion = nil
            let restore = $restoreDiscussion
            location?.reader = .init(
                token: token,
                generation: generation,
                beforePush: { [hideDiscussion] in restore.wrappedValue = hideDiscussion() },
                read: read,
            )
            if !awaitingTarget() {
                location?.pending = nil
            }
        }.task(id: readable) {
            if readable, !Task.isCancelled {
                await onRead?()
            }
        }.onChange(of: awaitingTarget()) { _, pending in
            if !pending, location?.reader?.token == token {
                location?.pending = nil
            }
        }.onDisappear {
            if location?.reader?.token == token {
                location?.reader = nil
            }
        }
    }
}

struct ReviewLinkRouting: ViewModifier {
    let launch: ReviewLaunch
    let window: UUID
    let windows: ReviewWindows
    let navigation: ReviewNavigation
    let follow: @MainActor (URL) -> Void
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismissWindow) private var dismissWindow
    @State private var sceneID: String?
    @State private var incoming: [URL] = []

    private var session: ReviewSession? {
        if case let .ready(session) = launch.runner.phase {
            return session
        }
        return nil
    }

    func body(content: Content) -> some View {
        content
            .environment(\.windowLocation, navigation.location)
        #if targetEnvironment(macCatalyst)
            .environment(\.settingsWindow, windows.settings)
        #endif
            .environment(\.openURL, OpenURLAction { url in
                guard url.scheme?.lowercased() == "mrreview" else { return .systemAction }
                follow(url)
                return .handled
            })
            .background(ReviewSceneID(id: $sceneID).frame(width: 0, height: 0))
            .onChange(of: navigation.id, initial: true) {
                windows.attach(window, navigation: navigation, generation: session?.generation)
            }
            .onDisappear { windows.detach(window) }
            .onChange(of: session?.generation) { old, _ in
                if old != nil {
                    navigation.location.pending = nil
                }
            }
            .onReceive(NotificationCenter.default
                .publisher(for: UIWindow.didBecomeKeyNotification))
            { notification in
                if let key = notification.object as? UIWindow,
                   key.windowScene?.session.persistentIdentifier == sceneID
                {
                    windows.becameKey(window)
                }
            }
            .onChange(of: sceneID) { drain() }
            .onOpenURL { url in
                #if targetEnvironment(macCatalyst)
                    incoming.append(url)
                    drain()
                #else
                    follow(url)
                #endif
            }
            .handlesExternalEvents(preferring: ["*"], allowing: ["*"])
    }

    private func drain() {
        guard let sceneID else { return }
        let urls = incoming
        incoming.removeAll()
        for url in urls {
            let freshScene = windows.consumeConnection(sceneID)
            guard let link = ReviewLink(url) else {
                navigation.message = "Check the plan, pull request, version or discussion link."
                continue
            }
            Task {
                let action = await windows.route(
                    link,
                    sender: navigation,
                    freshScene: freshScene,
                    generation: { session?.generation },
                    verify: { target in
                        guard let session else { throw ReviewClientError.unavailable }
                        return try await target.verified(in: session)
                    },
                    authorized: { target in session.map { target.authorized(in: $0) } ?? false },
                )
                if case let .activate(id) = action, id != window {
                    openWindow(value: id)
                    if freshScene, navigation.selection == nil, navigation.settings == nil,
                       navigation.preview == nil,
                       !navigation.pasting
                    {
                        dismissWindow(value: window)
                    }
                }
            }
        }
    }
}
