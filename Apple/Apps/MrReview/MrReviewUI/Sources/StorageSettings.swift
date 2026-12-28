import MrReviewCore
import OSLog
import SwiftUI

@MainActor @Observable
final class StoragePreferences {
    private let session: ReviewSession
    private(set) var sample: StorageSample?
    private(set) var status = Status.idle

    enum Status {
        case idle
        case working
        case sent
        case failed(any Error)
    }

    var working: Bool {
        switch status {
            case .working: true
            case .idle, .sent, .failed: false
        }
    }

    init(session: ReviewSession) {
        self.session = session
    }

    func refresh() async {
        guard !working else { return }
        status = .working
        do {
            let current = try await session.measureStorage()
            try Task.checkCancellation()
            sample = current
            status = .idle
        } catch is CancellationError {
            status = .idle
        } catch {
            failed(error)
        }
    }

    func apply(_ change: DownloadChange, to original: StorageSample) {
        guard !working else { return }
        status = .working
        Task {
            do {
                try await session.updateDownloads(change, from: original)
                // A failed measurement after a successful clear must not
                // offer a stale report for upload.
                sample = nil
                sample = try await session.measureStorage()
                status = .idle
            } catch {
                failed(error)
            }
        }
    }

    func send(_ original: StorageSample) {
        guard !working else { return }
        status = .working
        Task {
            do {
                try await session.sendStorageReport(original)
                status = .sent
            } catch {
                failed(error)
            }
        }
    }

    private func failed(_ error: any Error) {
        Logger(subsystem: "com.stuff.mrreview", category: "settings")
            .error("Could not complete the storage request.")
        status = .failed(error)
    }
}

struct StorageSettings: View {
    @State private var storage: StoragePreferences

    init(session: ReviewSession) {
        _storage = State(initialValue: StoragePreferences(session: session))
    }

    var body: some View {
        Form {
            if let sample = storage.sample {
                StoragePanel(
                    report: sample.report,
                    destination: sample.destination,
                    apply: { storage.apply($0, to: sample) },
                    send: { storage.send(sample) },
                )
                .disabled(storage.working)
            }
            StorageStatus(storage: storage)
        }
        .navigationTitle("Storage")
        .navigationBarTitleDisplayMode(.inline)
        .task { await storage.refresh() }
    }
}

private struct StorageStatus: View {
    let storage: StoragePreferences
    var body: some View {
        Section {
            switch storage.status {
                case .idle: EmptyView()
                case .working: ProgressView("Updating…")
                case .sent: Text("Report sent to your Mac.")
                case let .failed(error): Text(verbatim: explanation(error))
            }
            Button("Refresh Usage") {
                Task { await storage.refresh() }
            }
            .disabled(storage.working)
        }
    }
}
