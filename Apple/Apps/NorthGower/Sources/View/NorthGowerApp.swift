import SwiftUI

@main
struct NorthGowerApp: App {
    var body: some Scene {
        WindowGroup {
            if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil {
                GameWindow()
                    .gameRoot()
                    .statusBarHidden()
                    .persistentSystemOverlays(.hidden)
            }
        }
    }
}

struct GameWindow: View {
    @Environment(\.scenePhase) private var scenePhase
    @State private var host = GameHost()

    var body: some View {
        Group {
            switch host.phase {
                case let .loading(stage):
                    StartView(stage: stage)
                case let .failed(error):
                    StartFailure(error: error, retry: host.retry)
                case let .loaded(session, renderer, guide):
                    PlayView(
                        session: session,
                        renderer: renderer,
                        guide: guide,
                        active: scenePhase == .active,
                    ) { error in
                        host.frameFailed(error, in: session)
                    }
            }
        }
        .task(id: host.attempt) {
            await host.load { progress in try await PreparedGame.load(progress: progress) }
        }
    }
}

private struct StartFailure: View {
    @Environment(\.gameStyle) private var style
    let error: GameHost.Failure
    let retry: () -> Void

    var body: some View {
        VStack(spacing: style.panel.margin) {
            Text(.loadFailed).font(style.title)
            Text(message)
            Button(action: retry) { Text(.loadRetry) }
                .buttonStyle(.borderedProminent).tint(style.orange)
                .foregroundStyle(style.ink)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(style.ink.ignoresSafeArea())
    }

    private var message: LocalizedStringResource {
        guard case let .preparing(cause) = error else { return .loadRunning }
        return switch cause as? SceneError {
            case .unavailableMetal, .missingShader, .graphics, .allocation: .loadMetal
            case .frameEncoding: .loadRunning
            case .invalidCatalog, .invalidImage, .invalidSlice, .invalidGeometry, .missingSurface,
                 nil: .loadScene
        }
    }
}

#if DEBUG
    #Preview("Loading") { StartView(stage: .survey).gameRoot() }
    #Preview("Retry") {
        StartFailure(error: .preparing(SceneError.unavailableMetal), retry: {}).gameRoot()
    }
#endif
