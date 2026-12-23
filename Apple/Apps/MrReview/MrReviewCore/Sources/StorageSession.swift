import Foundation
import MrReviewAPI

/// The settings preview and the eventual POST must describe the same sample
/// and belong to the same pairing, even across a reset in another window.
public struct StorageSample: Sendable {
    public let report: ClientStorageReport
    public let destination: URL
    fileprivate let generation: UUID
}

extension ReviewSession {
    public func measureStorage() async throws -> StorageSample {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        let report = try await store.storageReport()
        guard generation == epoch else { throw ReviewClientError.superseded }
        return StorageSample(report: report, destination: grant.endpoint, generation: epoch)
    }

    public func updateDownloads(_ change: DownloadChange, from sample: StorageSample) async throws {
        guard let grant, sample.generation == generation else { throw ReviewClientError.superseded }
        try await store.updateDownloads(change, scope: grant.scope)
        guard sample.generation == generation else { throw ReviewClientError.superseded }
    }

    public func sendStorageReport(_ sample: StorageSample) async throws {
        guard let grant, sample.generation == generation else { throw ReviewClientError.superseded }
        do {
            try await grant.transport.sendStorageReport(sample.report)
            guard sample.generation == generation else { throw ReviewClientError.superseded }
        } catch {
            guard sample.generation == generation else { throw ReviewClientError.superseded }
            if (error as? ReviewClientError) == .rejected {
                await handle(error)
            }
            throw error
        }
    }
}
