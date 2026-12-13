import Testing
@testable import Where
import WhereCore

struct WhereBuildEnvironmentTests {
    private let infoDictionary: [String: Any] = [
        "WhereAudience": "development",
        "WhereAppGroupIdentifier": "group.com.stuff.where.development",
        "WherePrimaryAppIconName": "AppIcon",
        "CFBundleIdentifier": "com.stuff.where.development",
        "InstallerAppID": "where",
        "InstallerRepositoryURL": "https://github.com/kyleve/Stuff",
        "InstallerFeedURL": "https://kyleve.github.io/Stuff/updates.json",
        "InstallerGitSHA": String(repeating: "a", count: 40),
        "InstallerGitStatus": "clean",
        "InstallerChannel": "local",
        "InstallerRun": "unknown",
        "InstallerAttempt": "unknown",
    ]

    private func published(_ channel: String) -> [String: Any] {
        var info = infoDictionary
        info["InstallerChannel"] = channel
        info["InstallerRun"] = "1234"
        info["InstallerAttempt"] = "1"
        return info
    }

    @Test func localDevelopmentCanBrowseUpdatesWithoutEnablingSync() {
        let environment = WhereBuildEnvironment.current(
            infoDictionary: infoDictionary,
            processEnvironment: [:],
        )

        #expect(environment.audience == .development)
        #expect(environment.appGroupIdentifier == "group.com.stuff.where.development")
        #expect(environment.primaryAppIconName == "AppIcon")
        #expect(environment.distribution != nil)
        #expect(environment.storage == .localOnly(
            appGroupIdentifier: "group.com.stuff.where.development",
        ))
    }

    @Test(arguments: ["main", "pr-720"])
    func publishedDevelopmentBuildsSyncUsingTheDevelopmentAppGroup(_ channel: String) {
        let environment = WhereBuildEnvironment.current(
            infoDictionary: published(channel),
            processEnvironment: [:],
        )

        #expect(environment.storage == .cloudKit(
            appGroupIdentifier: "group.com.stuff.where.development",
        ))
    }

    @Test(arguments: ["InstallerRun", "InstallerGitStatus", "InstallerChannel", "InstallerAppID"])
    func anInvalidPublicationCannotEnableSync(_ field: String) {
        var info = published("main")
        info[field] = "other"
        let environment = WhereBuildEnvironment.current(
            infoDictionary: info,
            processEnvironment: [:],
        )

        #expect(environment.distribution == nil)
        #expect(environment.storage == .localOnly(
            appGroupIdentifier: "group.com.stuff.where.development",
        ))
    }

    @Test func hostedTestsAlwaysReceiveInMemoryStorage() {
        let environment = WhereBuildEnvironment.current(
            infoDictionary: published("main"),
            processEnvironment: ["XCTestConfigurationFilePath": "/tmp/WhereTests.xctest"],
        )

        #expect(environment.storage == .inMemory)
    }

    @Test func cloudKitValidationBuildUsesTheDevelopmentAppGroup() {
        let environment = WhereBuildEnvironment.current(
            infoDictionary: infoDictionary,
            processEnvironment: [:],
        )

        #expect(environment.storage(forCloudKitValidationBuild: true) == .cloudKit(
            appGroupIdentifier: "group.com.stuff.where.development",
        ))
    }
}
