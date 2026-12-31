import Foundation
@testable import NorthGower
import simd
import Testing
import UIKit

@MainActor
struct DriveSessionTests {
    private let date = Date(timeIntervalSince1970: 1_782_060_060)

    @Test func slowDrivesReduceTheSurfaceAndRetryOnlyOnceBeforeStopping() {
        var resolution = DrivingResolution()
        let full = resolution.pixels
        var time: TimeInterval = 0
        func run(_ count: Int, hz: Double) {
            for _ in 0 ..< count {
                time += 1 / hz
                resolution.sample(at: time, moving: true)
            }
        }
        run(48, hz: 60)
        run(1, hz: 2)
        run(48, hz: 60)
        #expect(resolution.pixels == full)
        run(58, hz: 30)
        let reduced = resolution.pixels
        #expect(reduced < full)
        // The first recovery window still contains some slow frames.
        // Cover one whole six-second window at the new speed as well.
        run(760, hz: 60)
        #expect(resolution.pixels == full)
        run(64, hz: 30)
        run(760, hz: 60)
        #expect(resolution.pixels == reduced)
        resolution.sample(at: time, moving: false)
        #expect(resolution.pixels == full)
    }

    @Test func holdingLookBackChangesCabsUntilReleaseOrPause() throws {
        let session = try game()
        session.firstFrame()
        session.perform(.garage, date: date)
        session.choose(.r68)
        session.perform(.camera, date: date)
        func view() -> Viewpoint {
            session.frame(at: 0, date: date, aspect: 0.46)
        }
        let front = view()
        session.hold(.lookBack, down: true)
        let rear = view()
        #expect(abs(front.eye.z - rear.eye.z) > 14)
        session.hold(.lookBack, down: false)
        #expect(view() == front)
        session.hold(.lookBack, down: true)
        session.perform(.garage, date: date)
        session.choose(.r68)
        #expect(!session.fingerDown(.lookBack))
        #expect(view() == front)
    }

    @Test func garageStopsTheDriveAndKeepsOnlyTheNewVehicleOnReset() throws {
        let session = try game()
        session.firstFrame()
        session.choose(.r68)
        #expect(session.instruments.vehicle == .opel)
        session.hold(.throttle, down: true)
        session.press(.keyboardD, date: date)
        func step(_ time: TimeInterval) {
            _ = session.frame(at: time, date: date, aspect: 1.6)
        }
        step(0)
        step(0.1)
        let trip = session.drive.car.trip
        #expect(trip > 0)
        #expect(session.press(.keyboardG, date: date))
        #expect(session.press(.keyboardG, date: date))
        #expect(session.screen == .garage)
        #expect(session.screen.freezesScene)
        #expect(!session.fingerDown(.throttle))
        #expect(!session.press(.keyboardW, date: date))
        session.release(.keyboardG)
        step(30)
        session.choose(.r68)
        #expect(session.screen == .driving)
        #expect(session.instruments.vehicle == .r68)
        #expect(session.instruments.speed == 0)
        step(50)
        #expect(abs(session.drive.seconds - 0.1) < 0.001)
        step(50.1)
        #expect(session.drive.car.trip == trip)
        #expect(session.drive.car.steer == 0)
        session.press(.keyboardR, date: date)
        #expect(session.instruments.vehicle == .r68)
        let railStart = session.instruments.pose.position
        #expect(simd_distance(railStart, session.survey.home.position) < 2)
        #expect(session.instruments.street == "Michelangelo Court")
        #expect(session.drive.car.journey != nil)
        #expect(session.drive.car.trip == 0)
        session.perform(.map, date: date)
        session.perform(.garage, date: date)
        session.choose(.opel)
        #expect(session.screen == .driving)
        #expect(session.instruments.vehicle == .opel)
    }

    @Test func throwingSwitchesTakesOnePressAndKeepsTheThrottleHeld() throws {
        let session = try game()
        session.firstFrame()
        session.perform(.garage, date: date)
        session.choose(.siemens)
        let start = try #require(session.survey.starts.first { $0.name == "Russvern Drive" })
        session.start(at: start.pose)
        let first = try #require(session.instruments.track)
        let preview = session.instruments.route
        #expect(first.metres > 20 && first.metres < 35)
        #expect(!preview.isEmpty)
        session.hold(.throttle, down: true)
        session.hold(.right, down: true)
        session.hold(.right, down: false)
        #expect(session.fingerDown(.throttle))
        #expect(session.instruments.route != preview)
        #expect(session.drive.car.journey?.nextSwitch.selected?.street == "Michelangelo Court")
        session.press(.keyboardX, date: date)
        session.press(.keyboardX, date: date)
        #expect(session.instruments.track == first)
        #expect(session.instruments.route == preview)
        session.release(.keyboardX)
        session.press(.keyboardD, date: date)
        session.release(.keyboardD)
        #expect(session.drive.car.journey?.nextSwitch.selected?.street == "Michelangelo Court")
        session.press(.keyboardLeftArrow, date: date)
        session.release(.keyboardLeftArrow)
        #expect(session.instruments.track == first)
        _ = session.frame(at: 0, date: date, aspect: 1.6)
        _ = session.frame(at: 0.1, date: date, aspect: 1.6)
        let trip = session.drive.car.trip
        #expect(trip > 0)
        session.perform(.map, date: date)
        #expect(!session.press(.keyboardX, date: date))
        session.perform(.toggleTracks, date: date)
        #expect(session.screen == .driving)
        #expect(session.drive.car.speed == 0)
        #expect(session.drive.car.trip == trip)
        #expect(session.instruments.track == nil && session.instruments.route.isEmpty)
        #expect(!session.fingerDown(.throttle))
        session.perform(.garage, date: date)
        session.choose(.powell)
        #expect(session.instruments.track == nil)
        session.perform(.map, date: date)
        session.perform(.toggleTracks, date: date)
        #expect(session.instruments.track != nil)
        session.perform(.garage, date: date)
        session.choose(.opel)
        #expect(session.instruments.track == nil && session.instruments.route.isEmpty)
    }

    @Test func simultaneousControlsKeepTheirOwnLifetime() {
        var input = DrivingControls()
        #expect(input.press(.keyboardW, on: .driving) == .handled)
        #expect(input.press(.keyboardUpArrow, on: .driving) == .handled)
        input.hold(.left, down: true)
        input.release(.keyboardW)
        #expect(input.input == DriverInput(turn: -1, throttle: 1))
        input.hold(.throttle, down: true)
        input.release(.keyboardUpArrow)
        input.hold(.left, down: false)
        #expect(input.input == DriverInput(throttle: 1))
        input.hold(.throttle, down: false)
        #expect(input.input == DriverInput())
        #expect(input.press(.keyboardC, on: .driving) == .perform(.camera))
        #expect(input.press(.keyboardC, on: .driving) == .handled)
        input.release(.keyboardC)
        #expect(input.press(.keyboardC, on: .driving) == .perform(.camera))
    }

    @Test func interruptionExcludesTheGapAndReleasesThePedals() throws {
        let session = try game()
        session.firstFrame()
        session.hold(.throttle, down: true)
        session.press(.keyboardA, date: date)
        session.select(.time(.sunset), date: date)
        func step(_ time: TimeInterval) {
            _ = session.frame(at: time, date: date, aspect: 1.6)
        }
        step(2)
        step(2.1)
        #expect(session.drive.car.speed > 0)
        #expect(session.drive.car.steer < 0)
        let pose = session.drive.car.pose
        let elapsed = session.drive.seconds
        session.interrupt()
        step(145)
        #expect(session.screen == .map)
        #expect(session.drive.car.pose == pose)
        session.perform(.conditions, date: date)
        session.select(.weather(.snow), date: date)
        step(146)
        #expect(session.drive.seconds == elapsed)
        #expect(session.instruments.conditions.season == .winter)
        session.resume()
        step(1001)
        #expect(session.drive.seconds == elapsed)
        #expect(session.drive.car.pose == pose)
        step(1001.1)
        #expect(abs(session.drive.seconds - 0.2) < 0.001)
        #expect(session.drive.car.speed < 0.6)
    }

    @Test func bothTouchPedalsCancelAndAnAccessibleHoldCanRelease() throws {
        let session = try game()
        session.firstFrame()
        let gas = HoldControl(session: session, pedal: .throttle)
        let steering = HoldControl(session: session, pedal: .right)
        gas.setHeld(true)
        #expect(steering.accessibilityActivate())
        _ = session.frame(at: 1, date: date, aspect: 0.46)
        _ = session.frame(at: 1.1, date: date, aspect: 0.46)
        #expect(session.drive.car.steer > 0)
        let peak = session.drive.car.speed
        #expect(peak > 0)
        gas.cancelTracking(with: nil)
        #expect(steering.accessibilityActivate())
        _ = session.frame(at: 1.2, date: date, aspect: 0.46)
        #expect(!gas.isSelected && !steering.isSelected)
        #expect(session.drive.car.speed < peak)
    }

    @Test func keyboardTransitionsOnlyConsumeRecognizedGameCommands() throws {
        let session = try game()
        #expect(!session.press(.keyboardW, date: date))
        session.firstFrame()
        #expect(!session.press(.keyboardTab, date: date))
        #expect(!session.release(.keyboardTab))
        #expect(session.press(.keyboardP, date: date))
        #expect(session.press(.keyboardP, date: date))
        #expect(session.screen == .map)
        #expect(session.release(.keyboardP))
        session.credits()
        #expect(!session.press(.keyboardR, date: date))
        #expect(!session.press(.keyboardLeftArrow, date: date))
        #expect(session.screen == .credits)
        #expect(session.press(.keyboardEscape, date: date))
        #expect(session.screen == .map)
        session.interrupt()
        #expect(session.press(.keyboardEscape, date: date))
        #expect(session.screen == .driving)
        #expect(session.frameRate == 30)
    }

    @Test func movingTheSameThumbAfterResetDoesNotRestartTheCar() throws {
        let session = try game()
        session.firstFrame()
        let gas = HoldControl(session: session, pedal: .throttle)
        gas.bounds.size = CGSize(width: 64, height: 64)
        gas.setHeld(true)
        let center = CGPoint(x: 32, y: 32)
        #expect(gas.continueHold(at: center))
        session.press(.keyboardR, date: date)
        #expect(!gas.continueHold(at: center))
        #expect(!gas.isSelected)
        #expect(!session.fingerDown(.throttle))
        gas.setHeld(true)
        #expect(gas.continueHold(at: center))
        #expect(!gas.continueHold(at: CGPoint(x: 100, y: 32)))
        #expect(!session.fingerDown(.throttle))
    }

    @Test func resetClearsAnAccessiblePedalEvenWhenTheHUDStaysMounted() throws {
        let session = try game()
        session.firstFrame()
        let gas = HoldControl(session: session, pedal: .throttle)
        #expect(gas.accessibilityActivate())
        #expect(session.frameRate == 60)
        session.press(.keyboardR, date: date)
        #expect(!session.fingerDown(.throttle))
        #expect(session.frameRate == 30)
        #expect(gas.accessibilityActivate())
        #expect(session.fingerDown(.throttle))
        #expect(gas.isSelected)
        session.interrupt()
        gas.reflectHold()
        #expect(!gas.isSelected)
    }

    @Test(arguments: [Vehicle.gvb15g, .boeing, .breda, .siemens, .powell])
    func tramsLoadTheirRunningSoundsBellAndGaragePreviewFromTheBundle(_ vehicle: Vehicle) throws {
        let files = try sceneFiles()
        let sound = try EngineSound(folder: files.folder, vehicle: vehicle)
        #expect(sound.vehicle == vehicle)
        let session = try game()
        session.firstFrame()
        session.perform(.garage, date: date)
        session.choose(vehicle)
        #expect(session.instruments.vehicle == vehicle)
        #expect(session.screen == .driving)
        #expect(UIImage(named: vehicle.rawValue + "-preview.webp") != nil)
    }

    @Test func onlyTheCableCarCanRingTheBellAndItCannotRingFromTheMenu() throws {
        let session = try game()
        session.firstFrame()
        session.perform(.bell, date: date)
        #expect(!session.soundEnabled)
        session.perform(.garage, date: date)
        session.choose(.powell)
        #expect(session.instruments.onboardAction == .bell)
        session.perform(.doors, date: date)
        #expect(session.drive.car.doors == .closed)
        session.perform(.map, date: date)
        #expect(!session.press(.keyboardE, date: date))
        session.perform(.bell, date: date)
        #expect(!session.soundEnabled)
        session.resume()
        #expect(session.press(.keyboardE, date: date))
        #expect(session.release(.keyboardE))
        #expect(session.soundEnabled)
        #expect(!session.reportAudioError)
        session.perform(.sound, date: date)
        #expect(!session.soundEnabled)
        session.perform(.garage, date: date)
        session.choose(.siemens)
        #expect(session.instruments.onboardAction == .doors(.open))
        session.perform(.bell, date: date)
        #expect(!session.soundEnabled)
    }

    @Test func aMissingLoopPausesBeforePresentingTheSoundError() throws {
        let files = try sceneFiles()
        let session = try DriveSession(
            map: files.drivingMap(),
            date: date,
            folder: files.folder.appending(path: "Missing"),
        )
        session.firstFrame()
        session.hold(.throttle, down: true)
        session.perform(.sound, date: date)
        #expect(!session.soundEnabled)
        #expect(session.reportAudioError)
        #expect(session.screen == .map)
        #expect(!session.fingerDown(.throttle))
        session.reportAudioError = false
        session.resume()
        #expect(!session.reportAudioError)
        #expect(session.frameRate == 30)
    }

    @Test func waitingForADrawableDoesNotAdvanceTheCar() throws {
        let session = try game()
        session.firstFrame()
        session.hold(.throttle, down: true)
        _ = session.frame(at: 1, date: date, aspect: 1)
        _ = session.frame(at: 1.1, date: date, aspect: 1)
        let trip = session.drive.car.trip
        let seconds = session.drive.seconds
        #expect(trip > 0)
        session.missedDrawable()
        _ = session.frame(at: 20, date: date, aspect: 1)
        #expect(session.drive.car.trip == trip)
        #expect(session.drive.seconds == seconds)
        _ = session.frame(at: 20.1, date: date, aspect: 1)
        #expect(session.drive.car.trip > trip)
    }

    @Test func throwingAParkedSwitchRepaintsTheTrackWithoutMovingTheCamera() throws {
        let session = try game()
        session.firstFrame()
        session.perform(.garage, date: date)
        session.choose(.powell)
        let pin = try #require(session.survey.starts.first { $0.name == "Russvern Drive" })
        session.start(at: pin.pose)
        let camera = session.frame(at: 0, date: date, aspect: 0.5)
        func frame() throws -> StillFrame {
            try #require(StillFrame(
                session: session,
                camera: camera,
                size: CGSize(width: 400, height: 800),
                date: date,
            ))
        }
        let initial = try frame()
        session.perform(.changeTrack(.cycle), date: date)
        let changed = try frame()
        #expect(changed != initial)
        session.perform(.changeTrack(.cycle), date: date)
        let restored = try frame()
        #expect(restored == initial)
    }

    @Test func doorCommandsWakeAParkedTrainAndFreezeWithTheMenu() throws {
        let session = try game()
        func sample(_ time: TimeInterval) -> StillFrame? {
            let camera = session.frame(at: time, date: date, aspect: 0.5)
            return StillFrame(
                session: session,
                camera: camera,
                size: CGSize(width: 400, height: 800),
                date: date,
            )
        }
        session.firstFrame()
        session.perform(.garage, date: date)
        session.choose(.siemens)
        let closed = try #require(sample(0))
        #expect(session.instruments.onboardAction == .doors(.open))
        #expect(session.press(.keyboardO, date: date))
        #expect(session.press(.keyboardO, date: date))
        #expect(session.release(.keyboardO))
        #expect(session.instruments.onboardAction == .doors(.close))
        #expect(session.frameRate == 60)
        #expect(sample(0.1) == nil)
        let opening = session.drive.car.doors
        session.perform(.map, date: date)
        #expect(!session.press(.keyboardO, date: date))
        session.perform(.doors, date: date)
        _ = sample(9)
        session.resume()
        _ = sample(10)
        #expect(session.drive.car.doors == opening)
        for frame in 1 ... 14 {
            _ = sample(10 + Double(frame) / 10)
        }
        #expect(session.drive.car.doors == .open)
        #expect(session.frameRate == 30)
        let open = try #require(sample(11.5))
        #expect(open != closed)
        session.perform(.doors, date: date)
        #expect(sample(11.6) == nil)
        session.perform(.reset, date: date)
        #expect(session.drive.car.doors == .closed)
        session.perform(.doors, date: date)
        session.perform(.garage, date: date)
        session.choose(.gvb15g)
        #expect(session.instruments.onboardAction == .doors(.open))
        #expect(session.drive.car.doors == .closed)
    }

    @Test func parkedFramesWakeForInputSunAndSignals() throws {
        let session = try game()
        func sample(_ time: TimeInterval, after seconds: TimeInterval = 0, width: CGFloat = 400)
            -> StillFrame?
        {
            let now = date.addingTimeInterval(seconds)
            let camera = session.frame(at: time, date: now, aspect: Float(width / 800))
            return StillFrame(
                session: session,
                camera: camera,
                size: CGSize(width: width, height: 800),
                date: now,
            )
        }

        #expect(sample(0) == nil)
        session.firstFrame()
        let parked = try #require(sample(0))
        #expect(sample(0.1) == parked)
        #expect(sample(0.2, after: 60) != parked)
        #expect(sample(0.3, width: 660) != parked)
        #expect(sample(0.4) == parked)
        #expect(sample(16.1) != parked)
        let amber = try #require(sample(16.2))
        session.pan(delta: [50, 0])
        #expect(sample(16.3) != amber)
        session.endPan()
        session.perform(.lights, date: date)
        #expect(sample(16.4) == nil)
        #expect(sample(16.55) == nil)
        #expect(sample(16.7) != nil)
        session.hold(.throttle, down: true)
        #expect(sample(16.9) == nil)
        #expect(session.drive.car.speed > 0)
    }

    @Test func onlyAPausedPreviewCanHoldAnimatedWeatherStill() throws {
        let session = try game()
        func sample(_ time: TimeInterval) -> StillFrame? {
            let camera = session.frame(at: time, date: date, aspect: 1)
            return StillFrame(
                session: session,
                camera: camera,
                size: CGSize(width: 400, height: 400),
                date: date,
            )
        }

        session.firstFrame()
        session.select(.time(.sunset), date: date)
        let sunset = try #require(sample(0))
        #expect(sample(0.1) != sunset)
        session.select(.weather(.rain), date: date)
        #expect(sample(0.2) == nil)
        session.perform(.conditions, date: date)
        let rain = try #require(sample(1))
        #expect(sample(20) == rain)
        session.select(.weather(.snow), date: date)
        let snow = try #require(sample(21))
        #expect(snow != rain)
        #expect(sample(31) == snow)
        session.resume()
        #expect(sample(32) == nil)
    }

    @Test func previewTracksTheLocalSunWithoutAdvancingTheTrip() throws {
        let session = try game()
        session.firstFrame()
        session.perform(.conditions, date: date)
        #expect(!session.instruments.lights)
        _ = session.frame(at: 30, date: date.addingTimeInterval(43200), aspect: 1)
        #expect(session.instruments.lights)
        #expect(session.drive.suspension.opening == 1)
        #expect(session.drive.seconds == 0)
        #expect(session.instruments.pose == session.survey.home)
    }

    @Test func everyDestinationMatchesTheTwoMapProjections() throws {
        let session = try game()
        session.firstFrame()
        let map = session.drive.map
        let bounds = map.survey.bounds.mapRect
        for size in [CGSize(width: 348, height: 278), CGSize(width: 632, height: 722)] {
            let projection = MapProjection(fitting: bounds, size: size)
            let field = projection.position(CGPoint(x: -1200, y: -1200))
            #expect(projection.destination(at: field, map: map) == nil)
            let tap = projection.position(CGPoint(x: -405.93036, y: 665.64833))
            let junction = try #require(projection.destination(at: tap, map: map))
            #expect(junction.name == "Fourth Line Road")
            #expect(abs(junction.pose.heading - 2.4316) < 0.001)
            for start in session.survey.starts {
                let point = start.pose.position.mapPoint
                let drawn = projection.position(point)
                #expect(projection.frame(bounds).contains(drawn))
                if start.pin != nil {
                    let pin = projection.pin(at: start.pose)
                    #expect(projection.destination(at: pin, map: map) == start)
                }
                let result = projection.roadPoint(drawn)
                #expect(abs(result.x - start.pose.x) < 0.001 && abs(result.y - start.pose.z) <
                    0.001)
            }
        }
        let school = try #require(session.survey.starts.first { $0.pin == .school })
        session.perform(.map, date: date)
        session.start(at: school.pose)
        #expect(session.screen == .driving)
        #expect(session.instruments.pose == school.pose)
        session.perform(.reset, date: date)
        #expect(session.instruments.pose == session.survey.home)
    }

    @Test func streetPhotosUseTheCarPositionAndBearing() throws {
        let survey = try sceneFiles().catalog.survey
        let crossing = try #require(survey.starts
            .first { $0.name == "Roger Stevens & Fourth Line" })
        let position = StreetPhotos.Position(pose: crossing.pose, origin: survey.origin)
        let coordinate = "45.131666,-75.716388"
        let apple = try #require(position.lookAround)
        #expect(apple.host() == "maps.apple.com")
        #expect(apple.query() == "coordinate=" + coordinate)
        let google = try #require(position.streetView)
        #expect(google.host() == "www.google.com")
        let query = try #require(google.query())
        #expect(query.contains("viewpoint=" + coordinate + "&heading=139&"))
    }

    @Test func bundledCreditsIncludeModelsAndLinkedSoftware() throws {
        let files = try sceneFiles()
        let guide = try DriveGuide(survey: files.catalog.survey, folder: files.folder)
        #expect(guide.credits.contains("SFSafeSymbols"))
        #expect(guide.credits.contains("Permission is hereby granted"))
        #expect(guide.credits.contains("three.js"))
    }

    private func game() throws -> DriveSession {
        let files = try sceneFiles()
        return try DriveSession(map: files.drivingMap(), date: date, folder: files.folder)
    }
}
