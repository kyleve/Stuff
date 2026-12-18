#if !targetEnvironment(macCatalyst)
    import Foundation
    import InstallerKit
    import InstallerKitUI
    import OSLog
    import SwiftUI

    /// Ordinary windows share the signed app's release channel, even before pairing or after a
    /// reader launch failure. The review service cannot choose an installation URL.
    @MainActor
    final class PhoneUpdates {
        private let installed: InstalledBuild
        private let defaults: UserDefaults

        /// Creating the model decodes and validates the cached catalog. Only an open update
        /// page needs it. All windows then share the model for the rest of the process.
        private(set) lazy var model = UpdateModel(service: UpdateService(
            installed: installed,
            preferences: PhoneUpdatePreferences(defaults: defaults),
            client: UpdateClient(session: URLSession(configuration: .ephemeral)),
            now: Date.init,
        ))

        init?(info: [String: Any], defaults: UserDefaults) {
            guard let installed = InstalledBuild(infoDictionary: info
                .compactMapValues { $0 as? String })
            else {
                Logger(subsystem: "com.stuff.mrreview", category: "updates")
                    .error("The installed app has no valid InstallerKit identity.")
                return nil
            }
            self.installed = installed
            self.defaults = defaults
        }

        var page: @MainActor @Sendable (Image?) -> AnyView {
            { [self] icon in
                AnyView(AppUpdatesView(
                    model: model,
                    branding: AppUpdateBranding(
                        name: String(localized: "Mr Review"),
                        subtitle: String(localized: "Plan and pull request review"),
                        icon: icon,
                    ),
                ))
            }
        }
    }

    /// Only the public InstallerKit catalog belongs here. A corrupt cache can be discarded
    /// without touching the review library, drafts or pairing.
    final class PhoneUpdatePreferences: UpdatePreferencesStoring {
        static let key = "MrReview.installerUpdates"
        private static let log = Logger(subsystem: "com.stuff.mrreview", category: "updates")
        private let defaults: UserDefaults

        init(defaults: UserDefaults) {
            self.defaults = defaults
        }

        var installerUpdates: UpdatePreferences {
            get {
                guard let value = defaults.object(forKey: Self.key)
                else { return .init(cached: nil) }
                do {
                    guard let data = value as? Data
                    else { throw CocoaError(.propertyListReadCorrupt) }
                    return try PropertyListDecoder().decode(UpdatePreferences.self, from: data)
                } catch {
                    Self.log.warning("Discarding unreadable update cache: \(error)")
                    defaults.removeObject(forKey: Self.key)
                    return .init(cached: nil)
                }
            }
            set {
                guard newValue.cached != nil else {
                    defaults.removeObject(forKey: Self.key)
                    return
                }
                do {
                    try defaults.set(PropertyListEncoder().encode(newValue), forKey: Self.key)
                } catch {
                    Self.log.error("Could not save update cache: \(error)")
                }
            }
        }
    }
#endif
