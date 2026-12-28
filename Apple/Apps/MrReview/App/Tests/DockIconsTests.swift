#if targetEnvironment(macCatalyst) || DEBUG
    import Foundation
    @testable import MrReview
    import Testing

    @MainActor
    struct DockIconsTests {
        @Test func onlySuccessfulChangesSurviveRelaunch() async throws {
            let suite = "DockIconsTests.\(UUID().uuidString)"
            let defaults = try #require(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            var applied: [String?] = []
            func open() -> DockIcons {
                DockIcons(defaults: defaults) { name in
                    if name == "missing" {
                        throw CocoaError(.fileNoSuchFile)
                    }
                    applied.append(name)
                }
            }

            let original = open()
            #expect(applied.isEmpty)
            try await original.setAlternateIconName("editor")
            await #expect(throws: CocoaError.self) {
                try await original.setAlternateIconName("missing")
            }
            #expect(original.alternateIconName == "editor")
            let reopened = open()
            #expect(reopened.alternateIconName == "editor")
            #expect(applied == ["editor", "editor"])
            try await reopened.setAlternateIconName(nil)
            #expect(open().alternateIconName == nil)
            #expect(applied == ["editor", "editor", nil])
        }

        @Test func removedAlternateRestoresThePrimaryWithoutRetrying() async throws {
            let suite = "DockIconsTests.\(UUID().uuidString)"
            let defaults = try #require(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            let previous = DockIcons(defaults: defaults) { _ in }
            try await previous.setAlternateIconName("retired")

            let updated = DockIcons(defaults: defaults) { _ in throw CocoaError(.fileNoSuchFile) }
            #expect(updated.alternateIconName == nil)
            let reopened = DockIcons(defaults: defaults) { _ in
                Issue.record("Retried a missing icon")
            }
            #expect(reopened.alternateIconName == nil)
        }
    }
#endif
