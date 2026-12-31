import Foundation
import Observation
import OSLog
import UIKit

/// One session owns motion, controls and audio. A map, preview or loss of
/// focus breaks the time interval and releases every held input at once.
@MainActor
@Observable
final class DriveSession {
    enum Screen {
        case starting
        case driving
        case map
        case garage
        case conditions
        case credits

        var freezesScene: Bool {
            switch self {
                case .map, .garage, .credits: true
                case .starting, .driving, .conditions: false
            }
        }
    }

    private(set) var screen = Screen.starting
    private(set) var instruments: Instruments
    private(set) var showInstruments = true
    private(set) var audioError: (any Error)?
    private var motor: EngineSound?
    private let folder: URL

    @ObservationIgnored private(set) var drive: Drive
    private var controls = DrivingControls()
    @ObservationIgnored private var previousTime: TimeInterval?
    @ObservationIgnored private var nextReading: TimeInterval = 0

    init(map: DrivingMap, date: Date, folder: URL) {
        let trip = Drive(map: map, date: date)
        drive = trip
        instruments = Instruments(trip)
        self.folder = folder
    }

    var soundEnabled: Bool {
        motor != nil
    }

    var survey: Survey {
        drive.map.survey
    }

    func firstFrame() {
        guard screen == .starting else { return }
        screen = .driving
    }

    func interrupt() {
        // A key-up can go to a different window. Drop commands too.
        controls = DrivingControls()
        if screen == .driving {
            open(.map)
        }
    }

    func resume() {
        guard screen != .starting else { return }
        open(.driving)
    }

    func credits() {
        guard screen == .map else { return }
        open(.credits)
    }

    private func open(_ destination: Screen) {
        previousTime = nil
        nextReading = 0
        controls.cancelHolds()
        drive.camera.release()
        refresh()
        guard destination != screen else { return }
        if screen == .driving {
            motor?.pause()
        }
        screen = destination
        if destination == .driving {
            do {
                if let motor, motor.vehicle != drive.car.vehicle {
                    self.motor = try EngineSound(folder: folder, vehicle: drive.car.vehicle)
                }
                try motor?.play()
            } catch {
                soundFailed(error)
            }
        }
    }

    func start(at pose: Pose) {
        guard screen != .starting else { return }
        motor?.stopEffects()
        drive.reset(to: pose)
        resume()
    }

    func choose(_ vehicle: Vehicle) {
        guard screen == .garage else { return }
        drive.selectVehicle(vehicle)
        resume()
    }

    func select(_ option: ConditionChoice, date: Date) {
        drive.select(option, date: date)
        refresh()
    }

    func perform(_ command: DriverCommand, date: Date) {
        guard screen != .starting else { return }
        switch command {
            case .toggleTracks:
                guard screen == .map, drive.car.vehicle.canFollowTracks else { return }
                motor?.stopEffects()
                drive.toggleTracks()
                resume()
            case let .changeTrack(command):
                changeTrack(command)
            case .map:
                open(screen == .map ? .driving : .map)
            case .dismiss:
                switch screen {
                    case .starting: break
                    case .driving, .credits: open(.map)
                    case .map, .garage, .conditions: resume()
                }
            case .garage:
                open(screen == .garage ? .driving : .garage)
            case .conditions:
                open(screen == .conditions ? .driving : .conditions)
            case .reset:
                start(at: survey.home)
            case .camera:
                drive.camera.cycle()
                refresh()
            case .lights:
                drive.toggleLights(date: date)
                refresh()
            case .bell:
                guard screen == .driving, drive.car.vehicle.onboardControl == .bell else { return }
                if motor == nil {
                    toggleSound()
                }
                do {
                    try motor?.ringBell()
                } catch {
                    soundFailed(error)
                }
            case .doors:
                guard screen == .driving else { return }
                drive.toggleDoors()
                refresh()
            case .instruments:
                showInstruments.toggle()
            case .sound:
                toggleSound()
        }
    }

    @discardableResult
    func press(_ key: UIKeyboardHIDUsage, date: Date) -> Bool {
        switch controls.press(key, on: screen) {
            case .unhandled: return false
            case .handled: return true
            case let .perform(command):
                perform(command, date: date)
                return true
        }
    }

    @discardableResult
    func release(_ key: UIKeyboardHIDUsage) -> Bool {
        controls.release(key)
    }

    func fingerDown(_ control: DrivingControl) -> Bool {
        controls.fingers.contains(control)
    }

    func hold(_ control: DrivingControl, down: Bool) {
        guard screen == .driving, down != fingerDown(control) else { return }
        controls.hold(control, down: down)
        if down, control == .left {
            changeTrack(.left)
        }
        if down, control == .right {
            changeTrack(.right)
        }
    }

    private func changeTrack(_ command: RailJourney.Command) {
        guard screen == .driving, drive.car.journey != nil else { return }
        drive.selectTrack(command)
        refresh()
    }

    func pan(delta: SIMD2<Float>) {
        guard screen == .driving else { return }
        drive.camera.rotate(delta: delta)
    }

    func endPan() {
        drive.camera.release()
    }

    func zoom(by factor: Float) {
        guard screen == .driving else { return }
        drive.camera.magnify(by: factor)
    }

    var reportAudioError: Bool {
        get { audioError != nil }
        set {
            if !newValue {
                audioError = nil
            }
        }
    }

    private func soundFailed(_ error: any Error) {
        Logger.game.warning("Vehicle audio stopped. \(String(describing: error), privacy: .public)")
        interrupt()
        motor = nil
        audioError = error
    }

    private func toggleSound() {
        if let motor {
            motor.pause()
            self.motor = nil
            return
        }
        do {
            let player = try EngineSound(folder: folder, vehicle: drive.car.vehicle)
            if screen == .driving {
                try player.play()
            }
            motor = player
        } catch {
            soundFailed(error)
        }
    }

    private func refresh() {
        let current = Instruments(drive)
        if current != instruments {
            instruments = current
        }
    }

    var frameRate: Int {
        switch screen {
            case .map, .garage, .credits, .conditions: return 15
            case .starting: return 60
            case .driving:
                let idle = drive.car.speed == 0 && !drive.car.doors.moving && controls
                    .input == DriverInput()
                return idle && !drive.camera.dragging ? 30 : 60
        }
    }

    func missedDrawable() {
        // Hold both motion and the sound of a moving panel while the
        // surface is unavailable. The next frame seeks into the slide.
        if drive.car.doors.moving {
            motor?.stopEffects()
        }
        previousTime = nil
    }

    func frame(at now: TimeInterval, date: Date, aspect: Float) -> Viewpoint {
        let elapsed = Float(max(0, now - (previousTime ?? now)))
        let input = controls.input
        let driving = screen == .driving
        switch screen {
            case .map, .garage, .credits: break
            case .starting, .conditions:
                drive.preview(at: date)
                refresh()
            case .driving:
                previousTime = now
                drive.advance(elapsed, input: input, date: date)
                if now >= nextReading {
                    refresh()
                    motor?.update(drive.car, throttle: input.throttle > 0)
                    nextReading = now + 1 / 30
                }
        }
        return drive.viewpoint(
            aspect: aspect,
            backwards: driving && input.lookBack,
            dt: min(0.15, elapsed),
        )
    }
}

extension Logger {
    static let game = Logger(subsystem: "com.stuff.northgower", category: "Game")
}
