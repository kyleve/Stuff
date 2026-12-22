import Foundation
import InstallerKit
import WhereCore

/// The host selects an audience at compile time and reads the signed build identity at launch.
///
/// Only the app and extension targets see `WHERE_*`; package modules receive
/// the concrete App Group, storage, and presentation values produced here.
struct WhereBuildEnvironment: Equatable {
    enum Audience: String, Equatable {
        case development
        case beta
        case appStore
    }

    let audience: Audience
    let appGroupIdentifier: String
    let primaryAppIconName: String
    let isRunningTests: Bool
    let distribution: InstalledBuild?

    var storage: SwiftDataStore.Storage {
        storage(forCloudKitValidationBuild: Self.validatesCloudKit)
    }

    func storage(
        forCloudKitValidationBuild validatesCloudKit: Bool,
    ) -> SwiftDataStore.Storage {
        if isRunningTests {
            return .inMemory
        }
        switch audience {
            case .development:
                // A local build can browse the same catalog as a download. Only a
                // published build has a validated channel, revision and run.
                return distribution?.publication != nil || validatesCloudKit
                    ? .cloudKit(appGroupIdentifier: appGroupIdentifier)
                    : .localOnly(appGroupIdentifier: appGroupIdentifier)
            case .beta, .appStore:
                return .cloudKit(appGroupIdentifier: appGroupIdentifier)
        }
    }

    @MainActor
    func makeWidgetRefresher(
        coordinator: DataCompatibilityCoordinator,
        admission: DataCompatibilityAdmission,
    ) -> any WidgetTimelineRefreshing {
        if isRunningTests {
            NoopWidgetTimelineRefresher()
        } else {
            WidgetCenterTimelineRefresher(
                appGroupIdentifier: appGroupIdentifier,
                coordinator: coordinator,
                admission: admission,
            )
        }
    }

    func makeWidgetReloader() -> any WidgetTimelineReloading {
        if isRunningTests {
            NoopWidgetTimelineReloader()
        } else {
            WidgetCenterTimelineReloader()
        }
    }

    static func current(
        infoDictionary: [String: Any] = Bundle.main.infoDictionary ?? [:],
        processEnvironment: [String: String] = ProcessInfo.processInfo.environment,
    ) -> WhereBuildEnvironment {
        let audience = compiledAudience
        let stampedAudience = requireString("WhereAudience", in: infoDictionary)
        precondition(
            stampedAudience == audience.rawValue,
            "WhereAudience does not match the target's compiler condition",
        )
        let installed = InstalledBuild(infoDictionary: infoDictionary
            .compactMapValues { $0 as? String })
        return WhereBuildEnvironment(
            audience: audience,
            appGroupIdentifier: requireString(
                "WhereAppGroupIdentifier",
                in: infoDictionary,
            ),
            primaryAppIconName: requireString(
                "WherePrimaryAppIconName",
                in: infoDictionary,
            ),
            isRunningTests: processEnvironment["XCTestConfigurationFilePath"] != nil,
            distribution: audience == .development && installed?.appID.rawValue == "where"
                ? installed : nil,
        )
    }

    private static func requireString(
        _ key: String,
        in infoDictionary: [String: Any],
    ) -> String {
        guard let value = infoDictionary[key] as? String, !value.isEmpty else {
            preconditionFailure("Where's Info.plist has no non-empty \(key)")
        }
        return value
    }

    #if WHERE_CLOUDKIT_VALIDATION
        private static let validatesCloudKit = true
    #else
        private static let validatesCloudKit = false
    #endif

    #if WHERE_DEVELOPMENT && WHERE_BETA
        #error("Exactly one Where audience compiler condition must be active")
    #endif
    #if WHERE_DEVELOPMENT && WHERE_APP_STORE
        #error("Exactly one Where audience compiler condition must be active")
    #endif
    #if WHERE_BETA && WHERE_APP_STORE
        #error("Exactly one Where audience compiler condition must be active")
    #endif

    #if WHERE_DEVELOPMENT
        private static let compiledAudience = Audience.development
    #elseif WHERE_BETA
        private static let compiledAudience = Audience.beta
    #elseif WHERE_APP_STORE
        private static let compiledAudience = Audience.appStore
    #else
        #error("A Where audience compiler condition must be active")
    #endif
}
