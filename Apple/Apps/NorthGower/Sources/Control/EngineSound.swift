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
        case cable(rolling: AVAudioPlayer, bell: AVAudioPlayer)
        case streetcar(motor: AVAudioPlayer, air: AVAudioPlayer, gong: AVAudioPlayer)
    }

    private struct DoorSounds {
        let opening: AVAudioPlayer
        let closing: AVAudioPlayer
        var active: AVAudioPlayer?

        mutating func stop() {
            opening.stop()
            closing.stop()
            active = nil
        }

        mutating func update(_ state: PassengerDoors) {
            let player: AVAudioPlayer
            let offset: Float
            switch state {
                case .open, .closed:
                    // Leave the latch sound to decay after the panel stops.
                    if (active === opening && state == .closed) ||
                        (active === closing && state == .open)
                    {
                        stop()
                    }
                    active = nil
                    return
                case let .opening(progress):
                    player = opening
                    offset = progress
                case let .closing(progress):
                    player = closing
                    offset = 1 - progress
            }
            let target = TimeInterval(offset * PassengerDoors.duration)
            guard active !== player || abs(player.currentTime - target) > 0.25 else { return }
            stop()
            active = player
            player.currentTime = target
            player.play()
        }
    }

    private var doors: DoorSounds?
    private var stopped = false
    private let motor: Motor
    private let road: AVAudioPlayer
    let vehicle: Vehicle

    private var loops: [AVAudioPlayer] {
        switch motor {
            case let .opel(idle, running): [idle, running, road]
            case let .r68(compressor, traction, air): [compressor, traction, air, road]
            case let .cable(rolling, _): [rolling, road]
            case let .streetcar(motor, air, _): [motor, air, road]
        }
    }

    init(folder: URL, vehicle: Vehicle) throws {
        func player(_ name: String, loops: Bool = true) throws -> AVAudioPlayer {
            let player = try AVAudioPlayer(contentsOf: folder.appending(path: name + ".wav"))
            player.enableRate = loops
            player.numberOfLoops = loops ? -1 : 0
            player.volume = loops ? 0 : 0.68
            guard player.prepareToPlay() else { throw PlaybackError.unavailable(name) }
            return player
        }
        self.vehicle = vehicle
        switch vehicle.family {
            case .opel:
                motor = try .opel(idle: player("idle"), running: player("run"))
            case .r68:
                motor = try .r68(
                    compressor: player("compressor"),
                    traction: player("traction"),
                    air: player("airbrake"),
                )
            case .powell:
                motor = try .cable(
                    rolling: player("cable"),
                    bell: player("cablebell", loops: false),
                )
            case .muni:
                motor = try .streetcar(
                    motor: player(vehicle.rawValue),
                    air: player("airbrake"),
                    gong: player("munibell", loops: false),
                )
            case .gvb15g:
                motor = try .streetcar(
                    motor: player("tram"),
                    air: player("airbrake"),
                    gong: player("gong", loops: false),
                )
        }
        road = try player("road")
        doors = vehicle.hasPassengerDoors ? try DoorSounds(
            opening: player("dooropen", loops: false),
            closing: player("doorclose", loops: false),
        ) : nil
    }

    func play() throws {
        guard loops.allSatisfy({ $0.play() }) else {
            pause()
            throw PlaybackError.unavailable(vehicle.rawValue)
        }
    }

    func ringBell() throws {
        guard case let .cable(_, bell) = motor else { return }
        bell.currentTime = 0
        guard bell.play() else { throw PlaybackError.unavailable("cablebell") }
    }

    func stopEffects() {
        doors?.stop()
        switch motor {
            case let .streetcar(_, _, gong), let .cable(_, gong): gong.stop()
            case .opel, .r68: break
        }
    }

    func pause() {
        stopEffects()
        for player in loops {
            player.pause()
        }
    }

    func update(_ car: Car, throttle: Bool) {
        doors?.update(car.doors)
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
            case let .cable(rolling, _):
                let pace = speed / car.spec.handling.maxSpeed
                let rumble = min(1, pace * 4) * (0.36 + pace * 0.36)
                set(rolling, rate: 0.54 + pace * 0.46, volume: rumble)
                let noise = pace * (car.brakes ? 0.33 : 0.062)
                set(road, rate: 0.45 + pace * 0.24, volume: max(noise, car.impact * 0.8))
            case let .streetcar(motor, air, gong):
                // Arm only after a stop so enabling sound in motion stays quiet.
                if speed == 0 {
                    stopped = true
                }
                if stopped, speed > 0.45 {
                    stopped = false
                    if throttle, car.speed > 0 {
                        gong.currentTime = 0
                        gong.play()
                    }
                }
                let power = throttle || car.speed < 0 || car.brakes
                let volume = 0.12 + min(1, speed / 2) * (power ? 0.68 : 0.36)
                set(motor, rate: 0.62 + speed * 0.064, volume: volume)
                set(air, rate: 1.29, volume: car.brakes ? min(0.31, speed * 0.16) : 0)
                set(road, rate: 0.59 + speed * 0.023, volume: max(speed * 0.012, car.impact * 0.74))
        }
    }

    private func set(_ player: AVAudioPlayer, rate: Float, volume: Float) {
        // AVAudioPlayer supports half through double speed.
        player.rate = rate.clamped(0.5, 2)
        player.setVolume(volume * 0.68, fadeDuration: 0.046)
    }
}
