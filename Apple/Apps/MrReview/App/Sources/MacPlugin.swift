#if targetEnvironment(macCatalyst)
    import Foundation
    import MrReviewUI
    import OSLog
    import UIKit

    /// Updates and Dock appearance share one native plug-in. A development
    /// build with native UIKit icons needs neither AppKit service.
    @MainActor
    final class MacPlugin {
        private(set) lazy var plugin: NSObject? = {
            do {
                guard let directory = Bundle.main.builtInPlugInsURL,
                      let bundle = Bundle(url: directory.appending(path: "MrReviewUpdates.bundle"))
                else { throw CocoaError(.fileNoSuchFile) }
                try bundle.loadAndReturnError()
                guard let type = bundle.principalClass as? NSObject.Type
                else { throw CocoaError(.executableLoad) }
                return type.init()
            } catch {
                let log = Logger(subsystem: "com.stuff.mrreview", category: "plugin")
                log.error("Could not load the Mac plug-in: \(error)")
                return nil
            }
        }()

        /// Wait for the first scene. The app's initializer can run before
        /// UIKit finishes determining which icons this installation supports.
        private(set) lazy var icons: any ReviewIconSetting = {
            let app = UIApplication.shared
            let change = NSSelectorFromString("setDockIcon:dark:")
            guard !app.supportsAlternateIcons, let plugin, plugin.responds(to: change)
            else { return app }

            return DockIcons(defaults: .standard) { name in
                func image(dark: Bool) throws -> URL? {
                    guard let name else { return nil }
                    return try ReviewIconCatalog.previewURL(forAlternateIconName: name, dark: dark)
                }
                let result = try plugin.perform(
                    change,
                    with: image(dark: false),
                    with: image(dark: true),
                )
                guard let applied = result?.takeUnretainedValue() as? NSNumber,
                      applied.boolValue else { throw CocoaError(.fileReadCorruptFile) }
            }
        }()
    }
#endif
