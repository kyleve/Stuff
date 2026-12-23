import MrReviewAPI
import SwiftUI

enum ServerConfirmation {
    case restart
    case disable
    case revoke(ServerDevice)
    case cleanup(ServerStorageInventory.Cleanup)

    fileprivate var title: String {
        switch self {
            case .restart: "Restart the server?"
            case .cleanup: "Remove unused comparisons?"
            case .disable: "Stop the server and turn off startup at login?"
            case let .revoke(device): "Revoke access for \(device.name)?"
        }
    }

    fileprivate var message: String {
        switch self {
            case let .cleanup(preview):
                "Remove \(preview.summary) from this Mac? Shared reviews, drafts and paired devices stay in place. This can’t be undone."
            case .restart:
                "Devices will reconnect automatically. Your drafts, reviews and pairings stay in place."
            case .disable:
                "Paired devices will be offline until you turn the server back on."
            case let .revoke(device):
                "\(device.subtitle)\n\nThis device must pair again before it can reconnect. Other devices will keep their access."
        }
    }
}

struct ConfirmServerAction: ViewModifier {
    @Bindable var model: ServerModel

    func body(content: Content) -> some View {
        content.alert(
            model.confirmation?.title ?? "",
            isPresented: $model.confirmingAction,
            presenting: model.confirmation,
        ) { action in
            Button("Cancel", role: .cancel) {}
            switch action {
                case let .cleanup(preview):
                    Button("Remove Comparisons", role: .destructive) { model.cleanup(preview) }
                case .restart:
                    Button("Restart", action: model.restart)
                case .disable:
                    Button("Stop Server", role: .destructive, action: model.disable)
                case let .revoke(device):
                    Button("Revoke", role: .destructive) { model.revoke(device) }
            }
        } message: { action in
            Text(action.message)
        }
    }
}

extension ServerModel {
    fileprivate var confirmingAction: Bool {
        get { confirmation != nil }
        set {
            if !newValue {
                confirmation = nil
            }
        }
    }
}
