#if canImport(SwiftData)
    import Foundation
    import SwiftData

    /// Persist one atomic registration snapshot. Keep searchable diagnostics
    /// alongside the payload so Inspector can examine a synthetic checkpoint.
    @Model
    public final class ServiceCheckpoint {
        public var state: Data
        public var registrationCount: Int
        public var grantCount: Int

        public init(state: Data, registrationCount: Int, grantCount: Int) {
            self.state = state
            self.registrationCount = registrationCount
            self.grantCount = grantCount
        }
    }

    public enum ServiceStorage {
        public static var modelTypes: [any PersistentModel.Type] {
            [ServiceCheckpoint.self]
        }

        public static func makeContainer(url: URL) throws -> ModelContainer {
            let schema = Schema(modelTypes)
            let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            return try ModelContainer(for: schema, configurations: [config])
        }
    }

    #if DEBUG
        /// This location is local to the app sandbox. There is deliberately no
        /// chooser for attaching Inspector to a running host's private registration.
        public enum ServiceFixture {
            public static var directory: URL {
                URL.applicationSupportDirectory.appending(
                    path: "Mr Review Service Fixture",
                    directoryHint: .isDirectory,
                )
            }

            public static var storeURL: URL {
                directory.appending(path: "fixture.store")
            }

            public static var modelTypes: [any PersistentModel.Type] {
                ServiceStorage.modelTypes
            }

            public static func makeContainer() throws -> ModelContainer {
                try FileManager.default.createDirectory(
                    at: directory,
                    withIntermediateDirectories: true,
                )
                return try seed(url: storeURL)
            }

            public static func seed(url: URL) throws -> ModelContainer {
                let container = try ServiceStorage.makeContainer(url: url)
                let context = ModelContext(container)
                if try context.fetchCount(FetchDescriptor<ServiceCheckpoint>()) == 0 {
                    let json = """
                    {"service":"39652383-266D-4419-A4A1-110083387465","state":{"checkout":"fixture","port":8787,"registrations":{"example":{"identity":"fixture","id":"demo"}},"grants":[],"revokedTokenHashes":[],"drafts":{},"answers":{}}}
                    """
                    context.insert(ServiceCheckpoint(
                        state: Data(json.utf8),
                        registrationCount: 1,
                        grantCount: 0,
                    ))
                    try context.save()
                }
                return container
            }
        }
    #endif
#endif
