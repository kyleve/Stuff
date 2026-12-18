import MrReviewAPI
import MrReviewCore
import Observation
import SwiftUI

/// One transient message per reader. Persistent status comes from the
/// connection itself, so it cannot return after an intervening reconnect.
@MainActor @Observable
final class ReviewToasts {
    struct Action {
        let title: String
        let perform: @MainActor () -> Void
    }

    struct Item: Identifiable {
        let id = UUID()
        let message: String
        let action: Action?

        var lifetime: Duration {
            action == nil ? .seconds(3) : .seconds(6)
        }
    }

    private(set) var current: Item?

    func show(_ message: String) {
        guard current?.message != message || current?.action != nil else { return }
        current = Item(message: message, action: nil)
    }

    func show(_ message: String, action: String, perform: @escaping @MainActor () -> Void) {
        // A second mark can have identical text but a different Undo target.
        current = Item(message: message, action: Action(title: action, perform: perform))
    }

    func dismiss(_ id: UUID) {
        if current?.id == id {
            current = nil
        }
    }

    func perform(_ id: UUID) {
        guard let item = current, item.id == id, let action = item.action else { return }
        current = nil
        action.perform()
    }
}

extension EnvironmentValues {
    @Entry var reviewToasts: ReviewToasts?
    @Entry var offlineToast: OfflineToast?
}

struct ReviewToastHost: ViewModifier {
    let session: ReviewSession
    let context: OfflineToast.Context
    let source: ProgressReview
    var interrupted = false
    @State private var toasts = ReviewToasts()
    @Environment(\.toastOwner) private var owner
    @Environment(\.reviewActive) private var active

    private var visible: Bool {
        active && (owner ?? .review) == .review
    }

    private var offline: OfflineToast? {
        guard visible,
              interrupted || session.connection.isOffline else { return nil }
        let pending = session.pendingProgress.count {
            $0.isDecision && $0.target.review.sameEdition(as: source) && session
                .progressIssues[$0.id] == nil
        }
        return OfflineToast(context: context, pending: pending, retry: { await session.refresh() })
    }

    func body(content: Content) -> some View {
        content
            .environment(\.reviewToasts, visible ? toasts : nil)
            .environment(\.offlineToast, offline)
            .onChange(of: visible) {
                if !visible, let id = toasts.current?.id {
                    toasts.dismiss(id)
                }
            }
    }
}

/// Keep actions fixed to the bottom. The collection measures this entire
/// stack, including a notice when no progress inventory has loaded yet.
struct ReviewBottomBar: View {
    @Environment(\.reviewBar) private var bar
    @Environment(\.reviewToasts) private var toasts
    @Environment(\.offlineToast) private var offline
    @Environment(\.reviewStyle) private var style
    @Environment(\.accessibilityVoiceOverEnabled) private var speaking

    var body: some View {
        VStack(spacing: 0) {
            if let toasts, let item = toasts.current {
                ReviewNotice(
                    message: item.message,
                    action: item.action.map { action in
                        .init(title: action.title) { toasts.perform(item.id) }
                    },
                )
                .task(id: item.id) {
                    AccessibilityNotification.Announcement(item.message).post()
                    do { try await Task.sleep(for: speaking ? .seconds(12) : item.lifetime) }
                    catch { return }
                    toasts.dismiss(item.id)
                }
            } else if let offline {
                offline
            }
            if let bar {
                ReviewBar(state: bar)
            }
        }
        .padding(
            .bottom,
            bar == nil && (offline != nil || toasts?.current != nil) ? style.floatingCapsule
                .clearance : 0,
        )
        .animation(style.notice.animation, value: toasts?.current?.id)
        .animation(style.notice.animation, value: offline != nil)
    }
}
