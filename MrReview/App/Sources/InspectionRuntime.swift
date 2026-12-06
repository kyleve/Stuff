#if DEBUG
    import Inspector
    import MrReviewCore
    import MrReviewServiceStorage
    import SwiftUI

    @MainActor
    final class InspectionRuntime: ApplicationRuntime {
        private let controller: InspectorModeController

        init(controller: InspectorModeController) {
            self.controller = controller
        }

        func setActive(_: Bool) {}

        func root() -> AnyView {
            // Only the rebuildable reader cache is exposed. Keep Keychain and the
            // rest of the app container outside Inspector's mutation surfaces.
            let configuration = InspectorConfiguration(
                title: "Mr Review",
                fileContainers: [],
                defaultsDomains: [],
                swiftDataSources: [
                    .init(
                        id: .init(rawValue: "reader"),
                        title: "Review cache",
                        storageRootURL: ReviewStorage.directory,
                        storeURL: ReviewStorage.storeURL,
                        modelTypes: ReviewStorage.modelTypes,
                        makeContainer: { try ReviewStorage.makeContainer() },
                    ),
                    .init(
                        id: .init(rawValue: "service-example"),
                        title: "Example Mac service data",
                        storageRootURL: ServiceFixture.directory,
                        storeURL: ServiceFixture.storeURL,
                        modelTypes: ServiceFixture.modelTypes,
                        makeContainer: { try ServiceFixture.makeContainer() },
                    ),
                ],
            )
            return AnyView(InspectorView(configuration: configuration, modeController: controller))
        }
    }
#endif
