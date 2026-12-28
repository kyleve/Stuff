import Foundation
import OSLog

/// Only closed operation names and numeric durations cross this boundary.
/// Never pass request or process errors to an interpolating logger.
struct Diagnostics: Sendable {
    enum Event: String, Sendable {
        case observationUnavailable
        case scanFailed
        case commandFailed
        case requestFailed
        case startupFailed
        case hintQueued
        case indexed
        case reconciled
    }

    let record: @Sendable (Event, Duration) -> Void

    static let system = Diagnostics { event, elapsed in
        let log = Logger(subsystem: "com.stuff.mrreview", category: "service")
        let duration = elapsed.components
        let milliseconds = duration.seconds * 1000 + duration.attoseconds / 1_000_000_000_000_000
        switch event {
            case .hintQueued: break
            case .indexed:
                log.debug("Indexed plan files in \(milliseconds, privacy: .public) ms")
            case .reconciled:
                log.debug("Reconciled library in \(milliseconds, privacy: .public) ms")
            default:
                log.error("Review service event \(event.rawValue, privacy: .public)")
        }
    }
}
