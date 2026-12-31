import SFSafeSymbols
import SwiftUI

struct MenuCommands: View {
    let session: DriveSession

    var body: some View {
        MenuLine(title: .mapHome, symbol: .arrowCounterclockwise) {
            session.perform(.reset, date: .now)
        }
        MenuLine(
            title: .garageChange,
            symbol: .carFill,
            value: session.instruments.vehicle.labels.name,
        ) {
            session.perform(.garage, date: .now)
        }
        MenuLine(title: .conditionsOpen, symbol: .sunHorizon) {
            session.perform(.conditions, date: .now)
        }
        MenuLine(
            title: .controlLights,
            symbol: .headlightHighBeam,
            value: session.instruments.lights ? .controlEnabled : .controlDisabled,
        ) {
            session.perform(.lights, date: .now)
        }
        MenuLine(
            title: session.showInstruments ? .controlHide : .controlShow,
            symbol: .gaugeWithDotsNeedle67percent,
        ) {
            session.perform(.instruments, date: .now)
        }
    }
}

#if DEBUG
    #Preview { VStack { MenuCommands(session: PreviewDrive.session()) }.gameRoot() }
#endif
