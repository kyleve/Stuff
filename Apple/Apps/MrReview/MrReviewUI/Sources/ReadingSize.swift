import BroadwayCore
import SFSafeSymbols
import SwiftUI

enum ReadingSize: String {
    case smaller
    case standard
    case larger
    case largest

    var scale: CGFloat {
        switch self {
            case .smaller: 0.85
            case .standard: 1
            case .larger: 1.15
            case .largest: 1.3
        }
    }
}

extension EnvironmentValues {
    @Entry var readingSize: Binding<ReadingSize> = .constant(.standard)
}

/// The app shares a preference across windows. Previews and snapshot fixtures
/// seed a fixed review root directly, independent of preferences on the device.
struct ReadingPreferences: ViewModifier {
    @AppStorage("review.readingSize") private var size = ReadingSize.standard

    func body(content: Content) -> some View {
        var themes = BThemes()
        themes[ReadingTheme.self].size = size
        return content
            .environment(\.readingSize, $size)
            .reviewRoot(themes: themes)
    }
}

struct ReadingSizePicker: View {
    @Environment(\.readingSize) private var size

    var body: some View {
        Picker("Reading Size", selection: size) {
            Text("Smaller").tag(ReadingSize.smaller)
            Text("Standard").tag(ReadingSize.standard)
            Text("Larger").tag(ReadingSize.larger)
            Text("Largest").tag(ReadingSize.largest)
        }
    }
}

struct ReadingSizeMenu: View {
    var body: some View {
        Menu {
            ReadingSizePicker().pickerStyle(.inline)
        } label: {
            Label("Reading Size", systemSymbol: .textformatSize)
        }
    }
}
