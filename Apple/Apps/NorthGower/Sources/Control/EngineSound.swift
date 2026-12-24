import AVFAudio
import Foundation

/// These are the same three seamless loops as the web game. Keep all
/// players together so a partial start cannot leave a motor playing.
@MainActor
final class EngineSound {
    enum PlaybackError: Error {
        case unavailable(String)
    }

    private let idle, running, road: AVAudioPlayer

    init(folder: URL) throws {
        func loop(_ name: String) throws -> AVAudioPlayer {
            let player = try AVAudioPlayer(contentsOf: folder.appending(path: name + ".wav"))
            player.enableRate = true
            player.numberOfLoops = -1
            player.volume = 0
            guard player.prepareToPlay() else { throw PlaybackError.unavailable(name) }
            return player
        }
        idle = try loop("idle")
        running = try loop("run")
        road = try loop("road")
    }

    func play() throws {
        guard idle.play(), running.play(), road.play() else {
            pause()
            throw PlaybackError.unavailable("Opel")
        }
    }

    func pause() {
        idle.pause()
        running.pause()
        road.pause()
    }

    func update(_ car: Opel, throttle: Bool) {
        let transmission = car.transmission
        let power = throttle || transmission.gear == -1
        let revs = transmission.rpm + (power ? 260 : 0)
        let blend = ((revs - 1250) / 1120).clamped(0, 1)
        let speed = abs(car.speed)
        let tyres = min(0.31, speed * 0.009) * (car.offRoad || car.brakes ? 1.6 : 1)
        func set(_ player: AVAudioPlayer, rate: Float, volume: Float) {
            // AVAudioPlayer supports half through double speed.
            player.rate = rate.clamped(0.5, 2)
            player.setVolume(volume * 0.68, fadeDuration: 0.046)
        }
        set(idle, rate: (revs + 80) / 1200, volume: (1 - blend) * (power ? 0.69 : 0.44))
        set(running, rate: revs / 4650, volume: blend * (power ? 0.8 : 0.46))
        set(
            road,
            rate: car.impact > 0 ? 0.46 : 0.61 + speed * 0.024,
            volume: max(tyres, 0.79 * car.impact),
        )
    }
}
