import AVFAudio
import Foundation

/// Load only the selected vehicle's loops. Keep all of its
/// players together so a partial start cannot leave a motor playing.
@MainActor
final class EngineSound {
    enum PlaybackError: Error {
        case unavailable(String)
    }

    private enum Motor {
        case opel(idle: AVAudioPlayer, running: AVAudioPlayer)
        case r68(compressor: AVAudioPlayer, traction: AVAudioPlayer, air: AVAudioPlayer)
    }

    private let motor: Motor
    private let road: AVAudioPlayer
    let vehicle: Vehicle

    private var players: [AVAudioPlayer] {
        switch motor {
            case let .opel(idle, running): [idle, running, road]
            case let .r68(compressor, traction, air): [compressor, traction, air, road]
        }
    }

    init(folder: URL, vehicle: Vehicle) throws {
        func loop(_ name: String) throws -> AVAudioPlayer {
            let player = try AVAudioPlayer(contentsOf: folder.appending(path: name + ".wav"))
            player.enableRate = true
            player.numberOfLoops = -1
            player.volume = 0
            guard player.prepareToPlay() else { throw PlaybackError.unavailable(name) }
            return player
        }
        self.vehicle = vehicle
        switch vehicle {
            case .opel:
                motor = try .opel(idle: loop("idle"), running: loop("run"))
            case .r68:
                motor = try .r68(
                    compressor: loop("compressor"),
                    traction: loop("traction"),
                    air: loop("airbrake"),
                )
        }
        road = try loop("road")
    }

    func play() throws {
        guard players.allSatisfy({ $0.play() }) else {
            pause()
            throw PlaybackError.unavailable(vehicle.rawValue)
        }
    }

    func pause() {
        for player in players {
            player.pause()
        }
    }

    func update(_ car: Car, throttle: Bool) {
        let speed = abs(car.speed)
        switch motor {
            case let .opel(idle, running):
                let transmission = car.transmission
                let power = throttle || transmission.gear == -1
                let revs = transmission.rpm + (power ? 260 : 0)
                let blend = ((revs - 1250) / 1120).clamped(0, 1)
                let tyres = min(0.31, speed * 0.009) * (car.offRoad || car.brakes ? 1.6 : 1)
                set(idle, rate: (revs + 80) / 1200, volume: (1 - blend) * (power ? 0.69 : 0.44))
                set(running, rate: revs / 4650, volume: blend * (power ? 0.8 : 0.46))
                set(
                    road,
                    rate: car.impact > 0 ? 0.46 : 0.61 + speed * 0.024,
                    volume: max(tyres, 0.79 * car.impact),
                )
            case let .r68(compressor, traction, air):
                let volume = min(1, speed * 0.73) * (throttle || car.speed < 0 ? 0.78 : 0.31)
                set(compressor, rate: 1, volume: 0.42)
                set(traction, rate: 0.48 + speed * 0.066, volume: volume)
                set(air, rate: 1, volume: car.brakes ? min(0.59, speed * 0.25) : 0)
                set(road, rate: 0.48 + speed * 0.016, volume: max(speed * 0.008, car.impact * 0.83))
        }
    }

    private func set(_ player: AVAudioPlayer, rate: Float, volume: Float) {
        // AVAudioPlayer supports half through double speed.
        player.rate = rate.clamped(0.5, 2)
        player.setVolume(volume * 0.68, fadeDuration: 0.046)
    }
}
