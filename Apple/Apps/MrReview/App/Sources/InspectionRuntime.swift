#if DEBUG
    import Inspector
    import MrReviewCore
    import MrReviewServiceStorage
    import MrReviewUI
    import SwiftUI

    @MainActor
    final class InspectionRuntime: ApplicationRuntime {
        private let controller: InspectorModeController
        private let copy = QueueInspection()
        private let canInspect: Bool

        init(controller: InspectorModeController, canInspect: Bool) {
            self.canInspect = canInspect
            self.controller = controller
        }

        func setActive(_: Bool) {}

        #if targetEnvironment(macCatalyst)
            func settings(windows: ReviewWindows) -> ReviewSettingsScene {
                // A restored Settings window must never open the regular store in Inspector.
                ReviewSettingsScene(launch: nil, inspect: nil, windows: windows)
            }
        #endif

        func root(window _: UUID, windows _: ReviewWindows) -> AnyView {
            let copy = copy
            let canInspect = canInspect
            let configuration = InspectorConfiguration(
                title: "Mr Review",
                fileContainers: [],
                defaultsDomains: [],
                swiftDataSources: [
                    .init(
                        id: .init(rawValue: "reader"),
                        title: "Drafts and pending sends · offline copy",
                        storageRootURL: URL.temporaryDirectory
                            .appending(path: "MrReviewInspection"),
                        modelTypes: QueueInspection.modelTypes,
                        makeContainer: {
                            guard canInspect else { throw ReviewClientError.unavailable }
                            return try copy.open()
                        },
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
