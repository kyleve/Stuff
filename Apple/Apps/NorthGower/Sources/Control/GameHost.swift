import Foundation
import Metal
import Observation
import OSLog

/// Loading owns the renderer on the concurrent executor, then transfers
/// it once to the main actor that drives this window's Metal view.
private struct PreparedGame {
    let renderer: Renderer
    let map: DrivingMap
    let folder: URL
    let guide: DriveGuide

    @concurrent
    static func load(progress: LoadingProgress) async throws -> sending PreparedGame {
        try Task.checkCancellation()
        guard let folder = Bundle.main.resourceURL else { throw SceneError.invalidCatalog }
        guard let device = MTLCreateSystemDefaultDevice() else { throw SceneError.unavailableMetal }
        let library = try device.makeDefaultLibrary(bundle: .main)
        let files = try SceneFiles(folder: folder)
        let map = try files.drivingMap()
        try Task.checkCancellation()
        let guide = try DriveGuide(survey: map.survey, folder: folder)
        let renderer = try Renderer(
            device: device,
            library: library,
            files: files,
            map: map,
            progress: progress,
        )
        try Task.checkCancellation()
        return PreparedGame(renderer: renderer, map: map, folder: folder, guide: guide)
    }
}

@MainActor
@Observable
final class GameHost {
    enum Phase {
        case loading(LoadingStage)
        case loaded(DriveSession, Renderer, DriveGuide)
        case failed(any Error)
    }

    private(set) var phase: Phase = .loading(.survey)
    private(set) var attempt = 0

    func retry() {
        guard case .failed = phase else { return }
        phase = .loading(.survey)
        attempt += 1
    }

    func load() async {
        guard case .loading = phase else { return }
        let run = attempt
        do {
            let prepared = try await PreparedGame.load { [weak self] stage in
                Task { @MainActor in
                    guard let self, run == self.attempt, case let .loading(current) = self.phase,
                          current.fraction < stage.fraction else { return }
                    self.phase = .loading(stage)
                }
            }
            guard !Task.isCancelled, run == attempt else { return }
            let session = DriveSession(map: prepared.map, date: .now, folder: prepared.folder)
            phase = .loaded(session, prepared.renderer, prepared.guide)
        } catch {
            guard !Task.isCancelled, run == attempt else { return }
            failed(error)
        }
    }

    func frameFailed(_ error: any Error, in session: DriveSession) {
        guard case let .loaded(active, _, _) = phase, active === session else { return }
        session.interrupt()
        failed(error)
    }

    private func failed(_ error: any Error) {
        Logger.game
            .error("Could not present the scene. \(String(describing: error), privacy: .public)")
        phase = .failed(error)
    }
}
