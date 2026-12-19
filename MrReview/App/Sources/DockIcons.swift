#if targetEnvironment(macCatalyst) || DEBUG
    import Foundation
    import MrReviewUI
    import OSLog

    /// AppKit's Dock override lasts for the running process. Restore it once
    /// per launch, keeping the signed application and its Finder icon intact.
    @MainActor
    final class DockIcons: ReviewIconSetting {
        private static let key = "MrReview.dockIcon"
        let supportsAlternateIcons = true
        let dockOnly = true
        private(set) var alternateIconName: String?
        private let defaults: UserDefaults
        private let apply: (String?) throws -> Void

        init(defaults: UserDefaults, apply: @escaping (String?) throws -> Void) {
            self.defaults = defaults
            self.apply = apply
            guard let saved = defaults.string(forKey: Self.key) else { return }
            do {
                try apply(saved)
                alternateIconName = saved
            } catch {
                // A later build can remove an alternate. AppKit already
                // displays the primary icon when the process starts.
                defaults.removeObject(forKey: Self.key)
                let log = Logger(subsystem: "com.stuff.mrreview", category: "icons")
                log
                    .warning(
                        "Could not restore the Dock icon: \(error.localizedDescription, privacy: .private)",
                    )
            }
        }

        func setAlternateIconName(_ name: String?) async throws {
            try apply(name)
            alternateIconName = name
            defaults.set(name, forKey: Self.key)
        }
    }
#endif
