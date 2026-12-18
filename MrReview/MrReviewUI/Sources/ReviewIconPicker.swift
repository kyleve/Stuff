import SFSafeSymbols
import SwiftUI

extension EnvironmentValues {
    @Entry var reviewIcons: ReviewIconSelection?
}

@MainActor
extension Image {
    init?(reviewIcon selection: ReviewIconSelection?, dark: Bool) {
        guard case let .success(catalog) = ReviewIconCatalog.bundled,
              let icon = catalog.selectedIcon(named: selection?.current) ?? catalog.icons.first,
              let image = icon.preview(dark: dark) else { return nil }
        self.init(uiImage: image)
    }
}

extension ReviewIconSelection {
    var title: String {
        dockOnly ? "Dock Icon" : "App Icon"
    }
}

struct ReviewIconPicker: View {
    let model: ReviewIconSelection
    @Environment(\.reviewStyle) private var style
    @Environment(\.scenePhase) private var scene
    @State private var dark = false

    var body: some View {
        Group {
            switch ReviewIconCatalog.bundled {
                case let .success(catalog):
                    IconList(model: model, catalog: catalog, dark: $dark)
                case .failure:
                    Text("This build is missing its icon previews.").foregroundStyle(.secondary)
            }
        }
        .navigationTitle(model.title)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: style.iconPreview.dark, initial: true) { _, value in dark = value }
        .onChange(of: scene, initial: true) { _, phase in
            if phase == .active {
                model.refresh()
            }
        }
    }
}

private struct IconList: View {
    let model: ReviewIconSelection
    let catalog: ReviewIconCatalog
    @Binding var dark: Bool

    var body: some View {
        List {
            Section("Preview") { IconPreviewControl(dark: $dark) }
            Section {
                ForEach(catalog.icons) { icon in
                    IconRow(
                        model: model,
                        icon: icon,
                        selected: catalog.alternateName(for: icon) == model.current,
                        dark: dark,
                    )
                }
            } footer: {
                IconFooter(model: model)
            }
        }
    }
}

private struct IconPreviewControl: View {
    @Binding var dark: Bool

    var body: some View {
        Picker("Preview", selection: $dark) {
            Text("Light").tag(false)
            Text("Dark").tag(true)
        }.pickerStyle(.segmented)
    }
}

private struct IconFooter: View {
    let model: ReviewIconSelection

    var body: some View {
        if case let .failed(error) = model.status {
            Text("Couldn’t change the icon. \(error.localizedDescription)")
        } else if model.dockOnly {
            Text(
                "This changes the Dock icon while Mr Review is running. It follows your Mac’s appearance.",
            )
        } else {
            #if targetEnvironment(macCatalyst)
                Text("Choose an icon for this Mac. macOS controls its appearance.")
            #else
                Text(
                    "Choose an icon for this device. Your Home Screen settings control its appearance.",
                )
            #endif
        }
    }
}

private struct IconRow: View {
    let model: ReviewIconSelection
    let icon: ReviewIconCatalog.Icon
    let selected: Bool
    let dark: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        Button {
            Task { await model.select(icon) }
        } label: {
            HStack(spacing: style.iconPreview.gap) {
                IconThumbnail(icon: icon, dark: dark)
                Text(verbatim: icon.displayName).foregroundStyle(.primary)
                Spacer()
                if icon.id == model.changing {
                    ProgressView()
                } else if selected {
                    Image(systemSymbol: .checkmark).foregroundStyle(.tint)
                }
            }.contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!model.supported || model.changing != nil)
        .accessibilityLabel(Text(verbatim: icon.displayName))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct IconThumbnail: View {
    let icon: ReviewIconCatalog.Icon
    let dark: Bool
    @Environment(\.reviewStyle) private var style

    var body: some View {
        let preview = style.iconPreview
        Group {
            if let thumbnail = icon.preview(dark: dark) {
                Image(uiImage: thumbnail).renderingMode(.original).resizable()
            } else {
                Image(systemSymbol: .photo)
            }
        }
        .frame(width: preview.size, height: preview.size)
    }
}

#if DEBUG
    import SnapshotKit

    @MainActor
    final class PreviewIcons: ReviewIconSetting {
        let supportsAlternateIcons = true
        var alternateIconName: String?
        func setAlternateIconName(_ name: String?) async throws {
            alternateIconName = name
        }
    }

    enum ReviewIconSnapshots: SnapshotProviding {
        static var snapshots: [SnapshotCase] {
            // The alternate appearance uses a separate PNG for each row.
            SnapshotCase(
                name: "Picker",
                configurations: SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    layoutTraits: [.phonePortrait],
                ) + SnapshotConfiguration.combinations(
                    devices: [.iPhoneFullContent],
                    colorSchemes: [.dark],
                    dynamicTypes: [.accessibility3],
                    layoutTraits: [.phonePortrait],
                ),
                settle: .settledAtLeast(minDuration: 0.6),
            ) {
                NavigationStack {
                    ReviewIconPicker(model: ReviewIconSelection(PreviewIcons()))
                }.reviewRoot()
            }
        }
    }

    #Preview("App icon") { ReviewIconSnapshots.snapshotPreviews }
#endif
