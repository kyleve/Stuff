import Foundation
import MrReviewAPI

enum PairingRoute {
    case local
    case tailscale
}

/// Returned only over the private command channel. Neither field belongs in a link.
struct PairingOffer: Codable {
    let address: String
    let code: String
}

/// The service has a single in-memory attempt budget, even when guesses come
/// from several clients. ContinuousClock includes time the mini spent asleep.
struct PairingWindow {
    private struct Challenge {
        let route: PairingRoute
        let verifier: String
        let expires: ContinuousClock.Instant
        var remaining = 5
    }

    private var challenge: Challenge?

    mutating func issue(for server: ReviewServer, now: ContinuousClock.Instant) -> PairingOffer {
        var code: String
        repeat {
            code = String(format: "%06d", Int32.random(in: 0 ... 999_999))
        } while digest(Data(code.utf8)) == challenge?.verifier
        challenge = Challenge(
            route: server.fingerprint == nil ? .tailscale : .local,
            verifier: digest(Data(code.utf8)),
            expires: now.advanced(by: .seconds(300)),
        )
        return PairingOffer(address: server.address, code: code)
    }

    mutating func consume(
        _ request: ReviewPairRequest,
        on route: PairingRoute,
        now: ContinuousClock.Instant,
    ) -> Bool {
        guard var current = challenge else { return false }
        challenge = nil
        guard now < current.expires else { return false }
        if request.isValid, route == current.route,
           digest(Data(request.code.utf8)) == current.verifier
        {
            return true
        }
        current.remaining -= 1
        if current.remaining > 0 {
            challenge = current
        }
        return false
    }
}
