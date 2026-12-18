#if !targetEnvironment(macCatalyst)
    import Foundation
    @_spi(Testing) import InstallerKit
    @testable import MrReview
    import Testing

    @MainActor
    struct PhoneUpdatesTests {
        @Test func reopeningUsesSignedChannelAndRestoresCachedCatalog() throws {
            let suite = "PhoneUpdatesTests.\(UUID().uuidString)"
            let defaults = try #require(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            let info = try #require(Bundle.main.infoDictionary)
            let installed = try #require(PhoneUpdates(info: info, defaults: defaults))
            guard case .local = installed.model.installed.source else {
                Issue.record("Expected the local channel from the host's InstallerKit stamp.")
                return
            }
            let checkedAt = Date(timeIntervalSinceReferenceDate: 1234)
            PhoneUpdatePreferences(defaults: defaults).installerUpdates = .init(cached: .init(
                feedURL: installed.model.installed.feedURL,
                checkedAt: checkedAt,
                catalog: .init(schemaVersion: 3, apps: []),
            ))

            let reopened = try #require(PhoneUpdates(info: info, defaults: defaults))
            #expect(reopened.model.state.snapshot?.checkedAt == checkedAt)

            var invalid = info
            invalid.removeValue(forKey: "InstallerChannel")
            #expect(PhoneUpdates(info: invalid, defaults: defaults) == nil)
        }

        @Test func firstVisitDiscardsCorruptCacheWithoutTouchingOtherSettings() throws {
            let suite = "PhoneUpdatesTests.\(UUID().uuidString)"
            let defaults = try #require(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            defaults.set(Data("invalid".utf8), forKey: PhoneUpdatePreferences.key)
            defaults.set(true, forKey: "unrelated")

            let info = try #require(Bundle.main.infoDictionary)
            let updates = try #require(PhoneUpdates(info: info, defaults: defaults))
            let openUpdates = updates.page
            #expect(defaults.object(forKey: PhoneUpdatePreferences.key) != nil)
            _ = openUpdates(nil)
            #expect(defaults.object(forKey: PhoneUpdatePreferences.key) == nil)
            #expect(updates.model.state.snapshot == nil)
            #expect(defaults.bool(forKey: "unrelated"))
        }
    }
#endif
