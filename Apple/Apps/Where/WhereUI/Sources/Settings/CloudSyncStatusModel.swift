import Observation
import WhereCore

@MainActor
@Observable
final class CloudSyncStatusModel {
    enum Account {
        case notConfigured
        case checking
        case checked(CloudAccountStatus)
        case failed(any Error)
    }

    private(set) var account: Account
    private let reader: (any CloudAccountStatusReading)?
    @ObservationIgnored private var revision = 0

    init(reader: (any CloudAccountStatusReading)?) {
        self.reader = reader
        account = reader == nil ? .notConfigured : .checking
    }

    func refresh() async {
        guard let reader, !Task.isCancelled else { return }
        revision += 1
        let request = revision
        account = .checking
        do {
            let status = try await reader.accountStatus()
            guard !Task.isCancelled, request == revision else { return }
            account = .checked(status)
        } catch {
            guard !Task.isCancelled, request == revision else { return }
            WhereLog.root(CloudSyncStatusLog.self)
                .accountCheckFailed(error: .restricted(.errorDetails, error))
            account = .failed(error)
        }
    }
}
