#if targetEnvironment(macCatalyst)
    import Foundation
    import SwiftUI

    @MainActor
    @Observable
    final class MacUpdates {
        private static let check = NSSelectorFromString("checkForUpdates")
        private let plugin: NSObject?
        private var canCheck = false

        init?(bridge: MacPlugin) {
            // Local builds embed the same AppKit bundle for the Dock but
            // only the release packager supplies a trusted Sparkle feed.
            guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil else { return nil }
            let observe = NSSelectorFromString("observeAvailability:")
            guard let plugin = bridge.plugin,
                  plugin.responds(to: Self.check),
                  plugin.responds(to: observe)
            else {
                plugin = nil
                return
            }
            self.plugin = plugin

            // The plug-in retains this Objective-C block and reports Sparkle's
            // current availability, including changes during a background check.
            let changed: @convention(block) @MainActor (Bool) -> Void = { [weak self] value in
                self?.canCheck = value
            }
            _ = plugin.perform(observe, with: changed as AnyObject)
        }

        var checkAction: (@MainActor @Sendable () -> Void)? {
            guard plugin != nil, canCheck else { return nil }
            return { [weak self] in
                guard let self, self.canCheck else { return }
                _ = self.plugin?.perform(Self.check)
            }
        }

        struct MenuItem: View {
            let updates: MacUpdates?

            var body: some View {
                if let updates {
                    if updates.plugin != nil {
                        Button("Check for Updates…") { updates.checkAction?() }
                            .disabled(!updates.canCheck)
                    } else {
                        Button("Reinstall Mr Review to Restore Updates") {}.disabled(true)
                    }
                }
            }
        }
    }
#endif
