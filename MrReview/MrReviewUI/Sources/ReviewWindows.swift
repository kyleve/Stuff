import MrReviewCore
import UIKit

/// Each window owns this object. Read the mounted reader at the instant of
/// routing, including after a network check. Remembering its opening URL would
/// match a thread the reviewer has already closed or a file they scrolled past.
@MainActor
final class WindowLocation {
    struct Reader {
        let token: UUID
        let generation: UUID
        var beforePush: @MainActor () -> Void = {}
        let read: @MainActor () -> ReviewLink
    }

    var reader: Reader?
    var pending: ReviewLink?
    private(set) var intent = UUID()

    func cancel() {
        reader = nil
        pending = nil
        intent = UUID()
    }

    func isOpening(_ link: ReviewLink, generation: UUID?) -> Bool {
        guard pending == link else { return false }
        guard let reader else { return true }
        return reader.generation == generation
    }

    func visible(in generation: UUID?) -> ReviewLink? {
        guard let reader, reader.generation == generation else { return nil }
        return reader.read()
    }
}

/// SwiftUI identifies a WindowGroup scene by an opaque UUID. Keep all private
/// route data in this process, never in the restored window value. UIKit knows
/// whether it created the receiving scene for the URL (including cold launch).
/// Only that empty scene can be consumed or dismissed by an external open.
@MainActor
public final class ReviewWindows: NSObject, UIApplicationDelegate {
    private var incoming = Set<String>()

    #if targetEnvironment(macCatalyst)
        public func application(
            _: UIApplication,
            configurationForConnecting session: UISceneSession,
            options: UIScene.ConnectionOptions,
        ) -> UISceneConfiguration {
            if !options.urlContexts.isEmpty {
                incoming.insert(session.persistentIdentifier)
            }
            // SwiftUI wraps the supplied delegate. Returning its preconfigured
            // delegate here makes it forward each selector back to itself.
            let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
            configuration.delegateClass = nil
            return configuration
        }
    #endif

    func consumeConnection(_ scene: String) -> Bool {
        incoming.remove(scene) != nil
    }

    private struct Window {
        let id: UUID
        weak var navigation: ReviewNavigation?
    }

    private struct Ticket {
        let requested: ReviewLink
        let destination: ReviewLink
        let generation: UUID?
    }

    enum Action: Equatable {
        case none
        case activate(UUID)
    }

    private var windows: [Window] = []
    #if targetEnvironment(macCatalyst)
        let settings = SettingsWindowRequest()
        var lastReader: UUID? {
            windows.last { $0.navigation != nil }?.id
        }
    #endif
    private var tickets = [UUID: Ticket]()
    private struct Resolution: Hashable {
        let link: ReviewLink
        let generation: UUID?
    }

    private var resolving = Set<Resolution>()

    func attach(_ id: UUID, navigation: ReviewNavigation, generation: UUID?) {
        windows.removeAll { $0.navigation == nil || $0.id == id }
        windows.append(Window(id: id, navigation: navigation))
        if let ticket = tickets.removeValue(forKey: id) {
            // A startup ticket has no verified data. Let the newly restored
            // session resolve that original URL under its own access checks.
            guard ticket.generation == nil || ticket.generation == generation else {
                navigation.message = "The connection changed. Open the link again under the current pairing."
                return
            }
            deliver(ticket, to: navigation)
        }
    }

    func detach(_ id: UUID) {
        windows.removeAll { $0.id == id }
    }

    func becameKey(_ id: UUID) {
        guard let index = windows.firstIndex(where: { $0.id == id }) else { return }
        let window = windows.remove(at: index)
        windows.append(window)
    }

    private func deliver(_ ticket: Ticket, to navigation: ReviewNavigation) {
        navigation.open(ticket.destination)
        navigation.location.pending = ticket.requested
    }

    /// A missed or failed freshness check opens independently. In particular,
    /// an old listing is insufficient evidence for activating a PR window.
    func route(
        _ link: ReviewLink,
        sender: ReviewNavigation,
        freshScene: Bool,
        generation: () -> UUID?,
        verify: (ReviewLink) async throws -> ReviewLink,
        authorized: (ReviewLink) -> Bool,
    ) async -> Action {
        let epoch = generation()
        let resolution = Resolution(link: link, generation: epoch)
        guard resolving.insert(resolution).inserted else { return .none }
        defer { resolving.remove(resolution) }
        if let pending = tickets.first(where: {
            $0.value.requested == link && $0.value.generation == epoch
        }) {
            return .activate(pending.key)
        }
        if let pending = windows.last(where: { $0.navigation?.location.isOpening(
            link,
            generation: epoch,
        ) == true }) {
            pending.navigation?.resume()
            return .activate(pending.id)
        }

        let intent = sender.location.intent
        var destination = link
        let candidates = windows.contains { window in
            guard let visible = window.navigation?.location.visible(in: epoch) else { return false }
            switch (link, visible) {
                case let (.plan(a), .plan(b)): return a.reviewID == b.reviewID
                case let (.pull(a, _), .pull(b, _)):
                    return a.number == b.number && a.repository.lowercased() == b.repository
                        .lowercased()
                default: return false
            }
        }
        if candidates {
            do {
                let verified = try await verify(link)
                guard !Task.isCancelled, generation() == epoch else { return .none }
                if authorized(verified) {
                    if let match = windows.last(where: { window in
                        guard let navigation = window.navigation, navigation.settings == nil,
                              navigation.preview == nil,
                              !navigation.pasting,
                              let current = navigation.location.visible(in: epoch)
                        else { return false }
                        return verified.matches(current)
                    }) {
                        let thread: Bool = switch verified {
                            case let .plan(plan): plan.thread != nil || plan.note != nil
                            case let .pull(_, pin): pin?.threadID != nil
                        }
                        if let navigation = match.navigation {
                            let target: ReviewPane = navigation.columns
                                .hasThread ? .thread : .discussion
                            navigation.visit(thread ? target : .review)
                        }
                        return .activate(match.id)
                    }
                    destination = verified
                }
            } catch {
                // The independent reader can offer a dated saved copy or
                // explain the failed request. Never disturb an existing editor.
                guard !Task.isCancelled, generation() == epoch else { return .none }
            }
        }

        let ticket = Ticket(requested: link, destination: destination, generation: epoch)
        if freshScene, sender.selection == nil, sender.location.intent == intent,
           !sender.pasting, sender.settings == nil, sender.preview == nil
        {
            deliver(ticket, to: sender)
            return .none
        }
        let id = UUID()
        tickets[id] = ticket
        return .activate(id)
    }
}
