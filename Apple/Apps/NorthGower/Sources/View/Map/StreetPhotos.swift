import Foundation
import SFSafeSymbols
import SwiftUI

struct StreetPhotos: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession

    var body: some View {
        let scene = StreetPhotos.Position(
            pose: session.instruments.pose,
            origin: session.survey.origin,
        )
        let layout = style.panel.stacked
            ? AnyLayout(VStackLayout(spacing: style.panel.spacing))
            : AnyLayout(HStackLayout(spacing: style.panel.spacing))
        layout {
            if let google = scene.streetView {
                Link(destination: google) {
                    Label { Text(.mapStreetView) } icon: {
                        Image(systemSymbol: .arrowUpRightSquare)
                            .font(.system(size: style.hud.symbolSize))
                    }
                }
            }
            if let apple = scene.lookAround {
                Link(destination: apple) {
                    Label { Text(.mapLookAround) } icon: {
                        Image(systemSymbol: .arrowUpRightSquare)
                            .font(.system(size: style.hud.symbolSize))
                    }
                }
            }
        }
        .buttonStyle(PanelButtonStyle(kind: .tile))
    }
}

extension StreetPhotos {
    /// Invert the original survey's local projection. Only opening a link
    /// shares the car's position with a provider. No device location is used.
    struct Position {
        let streetView: URL?
        let lookAround: URL?

        init(pose: Pose, origin: Survey.Origin) {
            let format = FloatingPointFormatStyle<Double>.number
                .locale(Locale(identifier: "en_US_POSIX"))
                .grouping(.never).precision(.fractionLength(6))
            let latitude = origin.latitude - Double(pose.z) / 111_133
            let longitude = origin.longitude + Double(pose.x) / 78666
            let coordinate = "\(latitude.formatted(format)),\(longitude.formatted(format))"
            let degrees = Int((pose.heading * 180 / .pi).rounded())
            var google = URLComponents()
            google.scheme = "https"
            google.host = "www.google.com"
            google.path = "/maps/@"
            google.queryItems = [
                URLQueryItem(name: "api", value: "1"),
                URLQueryItem(name: "map_action", value: "pano"),
                URLQueryItem(name: "viewpoint", value: coordinate),
                URLQueryItem(name: "heading", value: String((degrees % 360 + 360) % 360)),
                URLQueryItem(name: "pitch", value: "0"),
                URLQueryItem(name: "fov", value: "75"),
            ]
            streetView = google.url
            var apple = URLComponents()
            apple.scheme = "https"
            apple.host = "maps.apple.com"
            apple.path = "/look-around"
            apple.queryItems = [URLQueryItem(name: "coordinate", value: coordinate)]
            lookAround = apple.url
        }
    }
}

#if DEBUG
    #Preview { StreetPhotos(session: PreviewDrive.session()).frame(width: 305).gameRoot() }
#endif
