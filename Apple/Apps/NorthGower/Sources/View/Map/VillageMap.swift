import SwiftUI

struct VillageMap: View {
    @Environment(\.gameStyle) private var style
    let atlas: StreetAtlas
    let session: DriveSession
    let compact: Bool

    var body: some View {
        VStack(spacing: style.panel.spacing) {
            MapHeader(session: session, compact: compact)
            MapCanvas(atlas: atlas, session: session)
            DestinationPicker(session: session)
        }
        .padding(compact ? 10 : style.panel.margin)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(style.map.night)
    }
}

#if DEBUG
    #Preview {
        VillageMap(atlas: PreviewDrive.atlas, session: PreviewDrive.session(), compact: false)
            .gameRoot()
    }
#endif
