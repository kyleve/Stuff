import SwiftUI

struct PausePanel: View {
    @Environment(\.gameStyle) private var style
    let session: DriveSession
    let atlas: StreetAtlas
    let size: CGSize

    var body: some View {
        let stacked = size.width < 620
        let layout = stacked ? AnyLayout(VStackLayout(spacing: 0)) :
            AnyLayout(HStackLayout(spacing: 0))
        let compact = size.height < 560 || stacked
        layout {
            VillageMap(atlas: atlas, session: session, compact: compact)
                .frame(height: stacked ? size.height * 0.46 : nil)
            PauseActions(session: session, compact: compact)
                .frame(width: stacked ? nil : min(360, size.width * 0.41))
        }
        .frame(maxWidth: 980, maxHeight: 808)
        .foregroundStyle(.white)
        .background(style.panel.background)
        .clipShape(RoundedRectangle(cornerRadius: style.panel.radius * 1.5))
        .shadow(color: .black.opacity(0.48), radius: 22)
        .padding(compact ? 8 : 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(style.panel.shade.ignoresSafeArea())
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { session.resume() }
    }
}

#if DEBUG
    #Preview {
        PausePanel(
            session: PreviewDrive.session(),
            atlas: PreviewDrive.atlas,
            size: CGSize(width: 390, height: 770),
        ).gameRoot()
    }
#endif
