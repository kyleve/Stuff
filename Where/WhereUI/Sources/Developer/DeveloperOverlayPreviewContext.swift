#if DEBUG
    import PeriscopeTools

    /// Fully attached in-memory dependencies for developer-overlay previews and
    /// snapshots.
    @MainActor
    struct DeveloperOverlayPreviewContext {
        let model: WhereModel
        let modeController: WhereDeveloperLaunchController
        let inspector: PeriscopeInspector
        let overlayModel: DeveloperOverlayModel

        var environment: WhereEnvironment {
            .app(.init(
                model: model,
                updates: nil,
                developer: .init(
                    inspector: inspector,
                    launchController: modeController,
                    cardDesigner: nil,
                ),
            ))
        }
    }
#endif
