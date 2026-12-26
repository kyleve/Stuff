import SwiftUI

struct StartView: View {
    @Environment(\.gameStyle) private var style
    let stage: LoadingStage

    var body: some View {
        VStack(spacing: style.panel.margin) {
            VehicleProfile()
            HStack(alignment: .firstTextBaseline) {
                Text(.gameTitle).textCase(.uppercase)
                Spacer(minLength: style.panel.spacing)
                Text(stage.fraction, format: .percent.precision(.fractionLength(0)))
                    .foregroundStyle(style.orange)
            }
            .font(style.title)
            ProgressView(value: stage.fraction)
                .tint(style.orange)
                .accessibilityLabel(Text(.gameTitle))
            Text(stage.message).font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(style.panel.margin)
        .frame(maxWidth: 540)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(.white)
        .background(style.ink.ignoresSafeArea())
    }
}

private struct VehicleProfile: View {
    var body: some View {
        if let car = UIImage(named: "Opel.webp") {
            Image(uiImage: car).resizable().scaledToFit()
                .frame(maxHeight: 164)
                .shadow(color: .black.opacity(0.68), radius: 12, y: 9)
                .layoutPriority(-1)
                .accessibilityHidden(true)
        }
    }
}

extension LoadingStage {
    var message: LocalizedStringResource {
        switch self {
            case .survey: .loadSurvey
            case .textures: .loadTextures
            case .landscape: .loadLandscape
            case .vehicle: .loadVehicle
            case .lighting: .loadLighting
            case .firstFrame: .loadFirstFrame
        }
    }
}

#if DEBUG
    #Preview { StartView(stage: .textures(loaded: 26, total: 33)).gameRoot() }
#endif
