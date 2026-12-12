#if targetEnvironment(macCatalyst)
    import Foundation
    import OSLog
    import SwiftUI

    @MainActor
    @Observable
    final class MacUpdates {
        private static let check = NSSelectorFromString("checkForUpdates")
        private let plugin: NSObject?
        private var canCheck = false

        init?() {
            // Only the Mac release packager supplies a feed and the AppKit plug-in.
            let host = Bundle.main
            guard host.object(forInfoDictionaryKey: "SUFeedURL") != nil else { return nil }
            let observe = NSSelectorFromString("observeAvailability:")
            do {
                guard let directory = host.builtInPlugInsURL,
                      let bundle = Bundle(url: directory.appending(path: "MrReviewUpdates.bundle"))
                else { throw CocoaError(.fileNoSuchFile) }
                try bundle.loadAndReturnError()
                guard let type = bundle.principalClass as? NSObject.Type,
                      type.instancesRespond(to: Self.check),
                      type.instancesRespond(to: observe)
                else { throw CocoaError(.executableLoad) }
                plugin = type.init()
            } catch {
                let log = Logger(subsystem: "com.stuff.mrreview", category: "updates")
                log.error("Could not load the Mac updater: \(error)")
                plugin = nil
                return
            }

            // The plug-in retains this Objective-C block and reports Sparkle's
            // current availability, including changes during a background check.
            let changed: @convention(block) @MainActor (Bool) -> Void = { [weak self] value in
                self?.canCheck = value
            }
            _ = plugin?.perform(observe, with: changed as AnyObject)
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
