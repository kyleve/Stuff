import AppKit
import Combine
import Sparkle

/// The Catalyst host loads this macOS bundle once. Only Objective-C messages
/// cross the boundary so the iOS application never links AppKit or Sparkle.
@MainActor
@objc(MrReviewUpdates)
final class Plugin: NSObject {
    /// Development builds can set a Dock icon without configuring Sparkle.
    private lazy var controller = SPUStandardUpdaterController(
        startingUpdater: true,
        updaterDelegate: nil,
        userDriverDelegate: nil,
    )
    private var availability: AnyCancellable?
    private var appearance: AnyCancellable?

    /// The host resolves both trusted images from its icon catalog. Keep
    /// displaying the previous choice unless both appearances decoded.
    @objc(setDockIcon:dark:)
    func setDockIcon(_ light: URL?, dark: URL?) -> NSNumber {
        if light == nil, dark == nil {
            appearance = nil
            NSApplication.shared.applicationIconImage = nil
            return 1
        }
        guard let light, let dark,
              let day = Self.dockImage(light), let night = Self.dockImage(dark)
        else { return 0 }

        appearance = NSApplication.shared.publisher(for: \.effectiveAppearance)
            .map { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua }
            .removeDuplicates()
            .sink { isDark in
                NSApplication.shared.applicationIconImage = isDark ? night : day
            }
        return 1
    }

    /// Icon Composer exports edge-to-edge art. Give it the Mac icon grid's
    /// 100-point margin on each side of a 1024-point canvas. AppKit may ask
    /// for this drawing on any thread, so capture only the immutable pixels.
    private nonisolated static func dockImage(_ url: URL) -> NSImage? {
        guard let image = NSImage(contentsOf: url),
              let pixels = image.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return nil }
        return NSImage(size: NSSize(width: 512, height: 512), flipped: false) { bounds in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let inset = bounds.width * 100 / 1024
            context.draw(pixels, in: bounds.insetBy(dx: inset, dy: inset))
            return true
        }
    }

    @objc func observeAvailability(_ changed: @escaping @MainActor (Bool) -> Void) {
        availability = controller.updater.publisher(for: \.canCheckForUpdates)
            .sink { changed($0) }
    }

    @objc func checkForUpdates() {
        guard controller.updater.canCheckForUpdates else { return }
        controller.checkForUpdates(nil)
    }
}
