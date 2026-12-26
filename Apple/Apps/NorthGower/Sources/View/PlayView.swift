import Accessibility
import AVFAudio
import SwiftUI

struct PlayView: View {
    @Bindable var session: DriveSession
    let renderer: Renderer
    let guide: DriveGuide
    let active: Bool
    let failure: (any Error) -> Void

    var body: some View {
        GeometryReader { proxy in
            let layout = PlayLayout(size: proxy.size, screen: session.screen)
            ZStack(alignment: .bottomTrailing) {
                MetalRoad(session: session, renderer: renderer, active: active, failure: failure)
                    .padding(.bottom, layout.bottom)
                    .padding(.trailing, layout.side)
                    .ignoresSafeArea()
                GameOverlay(session: session, guide: guide, layout: layout)
            }
        }
        .onChange(of: active) {
            if !active {
                session.interrupt()
            }
        }
        .onReceive(NotificationCenter.default
            .publisher(for: AVAudioSession.didBecomeInactiveNotification))
        { _ in
            if session.soundEnabled {
                session.interrupt()
            }
        }
        .onChange(of: session.screen) {
            AccessibilityNotification.ScreenChanged().post()
        }
        .alert(Text(.loadAudio), isPresented: $session.reportAudioError) {
            Button(role: .cancel) {} label: { Text(.gameDone) }
        }
    }
}

/// Keep the same Metal view alive while conditions resize its live
/// preview. In portrait the menu sits below the car. In a wide window
/// both controls and scenery get their own column.
struct PlayLayout {
    let size: CGSize
    let side, bottom: CGFloat

    init(size: CGSize, screen: DriveSession.Screen) {
        self.size = size
        let inset = screen == .conditions
        let stacked = size.width < 638
        side = inset && !stacked ? min(420, max(342, size.width * 0.38)) : 0
        bottom = inset && stacked ? min(480, size.height * 0.665) : 0
    }
}

private struct GameOverlay: View {
    let session: DriveSession
    let guide: DriveGuide
    let layout: PlayLayout

    var body: some View {
        switch session.screen {
            case .starting: StartView(stage: .firstFrame)
            case .driving: DrivingHUD(session: session, atlas: guide.atlas, size: layout.size)
            case .map: PausePanel(session: session, atlas: guide.atlas, size: layout.size)
            case .garage: GaragePanel(session: session, size: layout.size)
            case .conditions:
                ConditionsPanel(
                    session: session,
                    short: layout.size.height < 600 || layout.bottom > 0,
                )
                .frame(
                    width: layout.side > 0 ? layout.side : nil,
                    height: layout.bottom > 0 ? layout.bottom : nil,
                )
            case .credits:
                CreditsPanel(contents: guide.credits) { session.perform(.dismiss, date: .now) }
        }
    }
}

#if DEBUG
    #Preview("Driving") {
        DrivingHUD(
            session: PreviewDrive.session(),
            atlas: PreviewDrive.atlas,
            size: CGSize(width: 730, height: 365),
        ).gameRoot()
    }
#endif
