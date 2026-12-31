import SwiftUI

struct MapShortcut: View {
    let session: DriveSession
    let atlas: StreetAtlas
    let diameter: CGFloat
    let vertical: Bool

    var body: some View {
        let info = session.instruments
        let stack = vertical ? AnyLayout(VStackLayout(alignment: .leading, spacing: 7)) :
            AnyLayout(HStackLayout(
                alignment: .bottom,
                spacing: 16,
            ))
        Button {
            session.perform(.map, date: .now)
        } label: {
            stack {
                Radar(atlas: atlas, pose: info.pose, route: info.route, diameter: diameter)
                StreetLabel(instruments: info, vertical: vertical)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(.controlMap))
        .accessibilityValue(Text(verbatim: info.street))
        .help(Text(.controlMap))
    }
}

#if DEBUG
    #Preview { MapShortcut(
        session: PreviewDrive.session(),
        atlas: PreviewDrive.atlas,
        diameter: 132,
        vertical: false,
    ).gameRoot() }
#endif
