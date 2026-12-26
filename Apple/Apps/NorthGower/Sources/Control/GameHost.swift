import Foundation
import Metal
import Observation
import OSLog

/// Loading owns the renderer on the concurrent executor, then transfers
/// it once to the main actor that drives this window's Metal view.
struct PreparedGame {
    let renderer: Renderer
    let map: DrivingMap
    let folder: URL
    let guide: DriveGuide

    @concurrent
    static func load(progress: LoadingProgress) async throws -> sending PreparedGame {
        try Task.checkCancellation()
        guard let folder = Bundle.main.resourceURL else { throw SceneError.invalidCatalog }
        guard let device = MTLCreateSystemDefaultDevice() else { throw SceneError.unavailableMetal }
        let library: any MTLLibrary
        do {
            library = try device.makeDefaultLibrary(bundle: .main)
        } catch {
            throw SceneError.graphics(error)
        }
        let files = try SceneFiles(folder: folder)
        let map = try files.drivingMap()
        try Task.checkCancellation()
        let guide = try DriveGuide(survey: map.survey, folder: folder)
        let renderer = try await Renderer(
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
        case failed(Failure)
    }

    enum Failure {
        case preparing(any Error)
        case drawing(any Error)
    }

    private(set) var phase: Phase = .loading(.survey)
    private(set) var attempt = 0
    @ObservationIgnored private var activeLoad: UUID?

    func retry() {
        guard case .failed = phase else { return }
        phase = .loading(.survey)
        attempt += 1
    }

    func load(using prepare: @MainActor (LoadingProgress) async throws -> PreparedGame) async {
        guard case .loading = phase, !Task.isCancelled else { return }
        // SwiftUI can restart a cancelled task without a tap on Retry. Give
        // each execution its own identity, separate from the button count.
        let run = UUID()
        activeLoad = run
        phase = .loading(.survey)
        defer {
            if activeLoad == run {
                activeLoad = nil
            }
        }
        do {
            let prepared = try await prepare { stage in
                try Task.checkCancellation()
                guard self.activeLoad == run else { throw CancellationError() }
                self.phase = .loading(stage)
            }
            guard !Task.isCancelled, run == activeLoad else { return }
            let session = DriveSession(map: prepared.map, date: .now, folder: prepared.folder)
            phase = .loaded(session, prepared.renderer, prepared.guide)
        } catch {
            guard !Task.isCancelled, run == activeLoad else { return }
            Logger.game
                .error("Could not load the scene. \(String(describing: error), privacy: .public)")
            phase = .failed(.preparing(error))
        }
    }

    func frameFailed(_ error: any Error, in session: DriveSession) {
        guard case let .loaded(active, _, _) = phase, active === session else { return }
        session.interrupt()
        Logger.game
            .error("Could not present the scene. \(String(describing: error), privacy: .public)")
        phase = .failed(.drawing(error))
    }
}
