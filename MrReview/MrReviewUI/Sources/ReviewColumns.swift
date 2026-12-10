import SwiftUI

/// One window owns the user's column choices. Hiding a list to make room for
/// the inspector is temporary, so a resize never writes a new preference.
@MainActor @Observable
final class ReviewColumns {
    var metrics = MrReviewStylesheet.Columns()
    var inspectorWidth = MrReviewStylesheet.Discussion().marginWidth
    var width: CGFloat = 0
    var compact = false
    var inboxHidden = false
    var navigatorHidden = false
    var wideNavigator = false
    var splitPreferred = false

    private var active: UUID?
    enum Panel {
        case plan(DiscussionReader)
        case code(PullReader, CodeReader)
    }

    private var panel: Panel?

    /// Keep the native inspector empty when an ordinary review replaces Home.
    /// Registering a reader should not install its discussion navigation stack.
    var presentedPanel: Panel? {
        inspecting ? panel : nil
    }

    var inspecting: Bool {
        switch panel {
            case let .plan(reader): reader.presented
            case let .code(_, code): code.presented
            case nil: false
        }
    }

    /// Only a reader action or discussion destination opens the inspector.
    /// The window can dismiss it, but a visibility callback from the previous
    /// review must never open or close a discussion in the next one.
    var inspectorPresentation: Binding<Bool> {
        guard inspecting, let owner = active else { return .constant(false) }
        return Binding(
            get: { self.active == owner && self.inspecting },
            set: { visible in
                guard !visible, self.active == owner else { return }
                switch self.panel {
                    case let .plan(reader): reader.presented = false
                    case let .code(_, code): code.presented = false
                    case nil: break
                }
            },
        )
    }

    private var requestedInbox = false

    var navigatorWidth: CGFloat {
        wideNavigator ? metrics.wideNavigator : metrics.navigator
    }

    private var available: CGFloat {
        width - metrics.minimumReader - (inspecting ? inspectorWidth : 0)
    }

    private var bothFit: Bool {
        available >= metrics.inbox + navigatorWidth
    }

    var canPin: Bool {
        !compact && available >= navigatorWidth && (!requestedInbox || bothFit)
    }

    var pinned: Bool {
        !navigatorHidden && canPin
    }

    var visibility: NavigationSplitViewVisibility {
        get {
            guard !compact, active != nil, width > 0 else { return .automatic }
            let fits = available >= metrics.inbox && (navigatorHidden || bothFit)
            return !inboxHidden && (fits || requestedInbox) ? .all : .detailOnly
        }
        set {
            guard !compact, active != nil, newValue != visibility else { return }
            if newValue == .detailOnly {
                inboxHidden = true
                requestedInbox = false
            } else if newValue == .all || newValue == .doubleColumn {
                // Opening Inbox in a narrow window temporarily borrows the
                // navigator's space. Its Files or Pages action still works.
                inboxHidden = false
                requestedInbox = !bothFit
            }
        }
    }

    func appeared(_ id: UUID, panel: Panel?) {
        if active != id {
            requestedInbox = false
        }
        active = id
        self.panel = panel
    }

    func inspectorChanged() {
        requestedInbox = false
    }

    func disappeared(_ id: UUID) {
        // A pushed reader can appear before the outgoing reader disappears.
        guard active == id else { return }
        active = nil
        panel = nil
        requestedInbox = false
    }

    func resized(_ value: CGFloat) {
        width = value
        if bothFit {
            requestedInbox = false
        }
    }
}

extension EnvironmentValues {
    @Entry var reviewColumns: ReviewColumns?
    @Entry var libraryNavigation: ReviewNavigation?
}
