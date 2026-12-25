import Foundation
import MrReviewAPI
import Observation
import OSLog
import ServiceManagement

struct ServerEvent: Identifiable {
    let id = UUID()
    let title: String
    let detail: String?
    let date: Date
}

/// The helper owns the library even when this object goes away.
/// Keep private challenges out of event history.
@MainActor @Observable
final class ServerModel {
    var page: ServerPage = .overview
    var confirmation: ServerConfirmation?
    var pairing: ServerPairing?

    enum StorageState {
        case loading
        case available(ServerStorageInventory)
        case cleaning
        case failed(any Error)
    }

    private(set) var storage: StorageState = .loading
    private(set) var storageRevision = 0
    let machineName = Host.current().localizedName ?? "This Mac"
    private var control: ServerControl?
    private var state: ServerSnapshot?
    private var registration = SMAppService.Status.notRegistered
    private(set) var activity: [ServerEvent] = []
    private(set) var isBusy = false
    private var failure: (any Error)?
    private var observing = false
    var installed: Bool {
        control != nil
    }

    var isChecking: Bool {
        state == nil && failure == nil && (control == nil || observing)
    }

    private var expiry: Task<Void, Never>?
    private var operationFailure: String?

    var libraryPath: String {
        control?.installation.checkout.path ?? ""
    }

    var libraryName: String {
        control?.installation.checkout.lastPathComponent ?? "Review library"
    }

    var apiVersion: String {
        state?.status.api.replacingOccurrences(of: "mr-review-", with: "") ?? "—"
    }

    var planCount: Int? {
        state?.status.planCount
    }

    var repositories: [ServerRepository]? {
        state?.status.repositories
    }

    var address: String? {
        state?.status.tailscaleAddress
    }

    var devices: [ServerDevice]? {
        state?.devices
    }

    var socketReady: Bool {
        state?.socketReady == true
    }

    var isServing: Bool {
        state?.status.ready == true
    }

    var isEnabled: Bool {
        registration == .enabled
    }

    var needsApproval: Bool {
        registration == .requiresApproval
    }

    var canPair: Bool {
        isServing && isEnabled && (address == nil || socketReady)
    }

    var issue: String? {
        if control ==
            nil
        {
            return failure == nil ? nil :
                "Check the signed app and its original installation path."
        }
        if needsApproval {
            return "Allow Mr Review Server in Login Items & Extensions."
        }
        if let operationFailure {
            return operationFailure
        }
        if isEnabled, state == nil,
           failure != nil
        {
            return "The server isn’t responding. Check Settings and try again."
        }
        if let state,
           !state.status.ready
        {
            return "Check that the library checkout is still available."
        }
        if address != nil,
           !socketReady
        {
            return "The private socket is unavailable. Check the startup job."
        }
        return nil
    }

    func connect() async throws {
        if control == nil {
            do { control = try ServerControl(installation: .bundled()) }
            catch {
                record(error, message: "Couldn’t open this installation.")
                throw error
            }
        }
        await inspect()
    }

    func refresh() {
        Task { await inspect(userInitiated: true) }
    }

    func inspect(userInitiated: Bool = false) async {
        guard let control, !observing, !isBusy else { return }
        observing = true
        defer { observing = false }
        registration = control.installation.service.status
        guard isEnabled else {
            update(nil)
            return
        }
        do {
            let snapshot = try await control.snapshot()
            guard !Task.isCancelled, !isBusy else { return }
            update(snapshot)
            if userInitiated {
                operationFailure = nil
                if page == .storage {
                    reloadStorage()
                }
            }
            failure = nil
        } catch {
            guard !Task.isCancelled, !isBusy else { return }
            if failure == nil {
                record(error, message: "Couldn’t reach the server.")
            }
            update(nil)
        }
    }

    private func update(_ snapshot: ServerSnapshot?) {
        if state?.status.processID != snapshot?.status.processID || state?.devices
            .map(\.id) != snapshot?.devices.map(\.id)
        {
            pairing = nil
            reloadStorage()
        }
        if state?.status.processID != snapshot?.status.processID {
            add(snapshot == nil ? "Server disconnected" : "Connected to the server")
        }
        if state?.status.reconciledAt != snapshot?.status.reconciledAt,
           let date = snapshot?.status.reconciledAt
        {
            activity.removeAll { $0.title == "Library checked" }
            activity.append(ServerEvent(
                title: "Library checked",
                detail: date.formatted(),
                date: date,
            ))
            activity.sort { $0.date > $1.date }
        }
        state = snapshot
    }

    /// A changed device list invalidates the old reports, even if an earlier
    /// measurement of the same server is still running.
    private func reloadStorage() {
        if case .cleanup = confirmation {
            confirmation = nil
        }
        storage = .loading
        storageRevision += 1
    }

    func inspectStorage() async {
        guard let control, state != nil else { return }
        if case .cleaning = storage {
            return
        }
        let revision = storageRevision
        storage = .loading
        do {
            let inventory = try await control.storage()
            guard !Task.isCancelled, revision == storageRevision else { return }
            storage = .available(inventory)
        } catch {
            guard !Task.isCancelled, revision == storageRevision else { return }
            storage = .failed(error)
            record(error, message: "Couldn’t measure storage.")
        }
    }

    func cleanup(_ preview: ServerStorageInventory.Cleanup) {
        guard case let .available(inventory) = storage, inventory.cleanup == preview else { return }
        perform("Couldn’t confirm cleanup. Check the refreshed storage before retrying.") { control in
            self.storage = .cleaning
            do {
                let updated = try await control.cleanup(preview)
                self.storage = .available(updated)
                self.add("Storage cleanup completed")
            } catch {
                // The server may already have applied the cleanup when a reply
                // is lost. Never present the previous estimate for a retry.
                self.reloadStorage()
                throw error
            }
        }
    }

    func pair() {
        guard canPair else { return }
        perform("Couldn’t create a pairing code.") { control in
            let offer = try await control.pair()
            self.pairing = offer
            self.expiry?.cancel()
            self.expiry = Task { [weak model = self, id = offer.id, expires = offer.expires] in
                do { try await Task.sleep(for: .seconds(max(0, expires.timeIntervalSinceNow))) }
                catch { return }
                if model?.pairing?.id == id {
                    model?.pairing = nil
                }
            }
            self.add("Pairing code created")
        }
    }

    func revoke(_ device: ServerDevice) {
        perform("Couldn’t revoke the device. Check Devices before retrying.") { control in
            try await control.revoke(device)
            self.add("Device access revoked")
        }
    }

    func restart() {
        perform("Couldn’t restart the server. Check Settings.") { control in
            self.pairing = nil
            try await self.update(control.restart())
            self.add("Server restarted")
        }
    }

    func enable() {
        perform("Couldn’t enable startup. Check Login Items & Extensions.") { control in
            try await self.update(control.start())
            self.add(self.state == nil ? "Waiting for approval" : "Server started")
        }
    }

    func disable() {
        perform("Couldn’t disable startup. Check Login Items & Extensions.") { control in
            try await control.installation.unregister()
            self.update(nil)
            self.add("Server disabled")
        }
    }

    func openSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    private func perform(
        _ message: String,
        _ action: @escaping @MainActor (ServerControl) async throws -> Void,
    ) {
        guard let control, !isBusy, !isChecking else { return }
        isBusy = true
        operationFailure = nil
        Task {
            do { try await action(control) }
            catch {
                record(error, message: message)
                operationFailure = message
            }
            isBusy = false
            await inspect()
        }
    }

    private func record(_ error: any Error, message: String) {
        failure = error
        Logger(subsystem: "com.stuff.mrreview.server", category: "management")
            .error("\(message, privacy: .public)")
        add(message)
    }

    private func add(_ title: String) {
        activity.insert(ServerEvent(title: title, detail: nil, date: .now), at: 0)
        if activity.count > 50 {
            activity.removeLast()
        }
    }
}
