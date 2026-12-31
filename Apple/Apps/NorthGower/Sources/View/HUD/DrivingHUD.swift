import SwiftUI

struct DrivingHUD: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let atlas: StreetAtlas
    let size: CGSize

    private var margin: CGFloat {
        compact ? 10 : 28
    }

    private var compact: Bool {
        size.width < 760 || size.height < 475
    }

    private var touch: Bool {
        #if targetEnvironment(macCatalyst)
            false
        #else
            true
        #endif
    }

    private var diameter: CGFloat {
        if !touch {
            return min(202, max(116, size.height * 0.246))
        }
        return min(142, max(95, min(size.width * 0.305, size.height * 0.283)))
    }

    var body: some View {
        VStack(spacing: compact ? 10 : 18) {
            VStack(alignment: .leading, spacing: compact ? 5 : 10) {
                DriveToolbar(session: session, compact: compact)
                if session.instruments.onboardAction != nil || session.instruments.track != nil {
                    let stack = style.panel.stacked && size.width < 690
                    let row = stack
                        ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                        : AnyLayout(HStackLayout(alignment: .top, spacing: 6))
                    row {
                        if let action = session.instruments.onboardAction {
                            OnboardButton(action: action) {
                                session.perform(action.command, date: .now)
                            }
                            .layoutPriority(1)
                        }
                        if let sign = session.instruments.track {
                            if !stack {
                                Spacer(minLength: 0)
                            }
                            TrackIndicator(sign: sign) {
                                session.perform(.changeTrack(.cycle), date: .now)
                            }
                            .layoutPriority(1)
                        }
                    }
                }
            }
            .padding(.horizontal, margin)
            Spacer(minLength: 0)
            // On a short portrait screen the camera cutout can inset one
            // side of the toolbar. Centre the lower controls on the road
            // so the gauge stays clear of the car's right rear wheel.
            VStack(spacing: compact ? 10 : 18) {
                if session.showInstruments {
                    Dashboard(
                        session: session,
                        atlas: atlas,
                        diameter: diameter,
                        vertical: touch || size.width < 800,
                    )
                }
                if touch {
                    Pedals(session: session, width: size.width - margin * 2)
                }
            }
            .padding(.horizontal, margin)
            .ignoresSafeArea(
                .container,
                edges: touch && size.height > size.width ? .horizontal : [],
            )
        }
        .overlay(alignment: .bottom) {
            if !touch, !compact, size.width > 1150, session.showInstruments,
               session.instruments.kilometres < 0.007
            {
                DrivingHints(onRails: session.instruments.track != nil)
            }
        }
        .foregroundStyle(.white)
        .padding(.vertical, margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct Dashboard: View {
    let session: DriveSession
    let atlas: StreetAtlas
    let diameter: CGFloat
    let vertical: Bool

    var body: some View {
        let instruments = session.instruments
        HStack(alignment: .bottom) {
            MapShortcut(
                session: session,
                atlas: atlas,
                diameter: diameter * 0.85,
                vertical: vertical,
            )
            Spacer(minLength: 6)
            Tachometer(instruments: instruments, diameter: diameter)
        }
    }
}

#if DEBUG
    #Preview {
        DrivingHUD(
            session: PreviewDrive.session(),
            atlas: PreviewDrive.atlas,
            size: CGSize(width: 390, height: 745),
        ).gameRoot()
    }
#endif
