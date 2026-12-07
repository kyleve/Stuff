import AppKit
import Combine
import Sparkle

/// The Catalyst host loads this macOS bundle once. Only Objective-C messages
/// cross the boundary so the iOS application never links AppKit or Sparkle.
@MainActor
@objc(MrReviewUpdates)
final class Plugin: NSObject {
    private let controller = SPUStandardUpdaterController(
        startingUpdater: true,
        updaterDelegate: nil,
        userDriverDelegate: nil,
    )
    private var availability: AnyCancellable?

    @objc func observeAvailability(_ changed: @escaping @MainActor (Bool) -> Void) {
        availability = controller.updater.publisher(for: \.canCheckForUpdates)
            .sink { changed($0) }
    }

    @objc func checkForUpdates() {
        guard controller.updater.canCheckForUpdates else { return }
        controller.checkForUpdates(nil)
    }
}
