import SwiftUI

struct AppearanceSettings: View {
    let focus: SettingsRoute
    @Environment(\.reviewIcons) private var icons

    var body: some View {
        SettingsFocusScope(route: focus) {
            Form {
                Section {
                    ReadingSizePicker().settingsRow(.readingSize)
                } footer: {
                    Text(
                        "Adjust the text in plans and code reviews across all windows on this device.",
                    )
                }
                if let icons, icons.supported {
                    Section {
                        NavigationLink(value: SettingsRoute.icon) {
                            IconSettingsLabel(model: icons)
                        }
                    }
                }
            }
        }
        .navigationTitle("Appearance")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct IconSettingsLabel: View {
    let model: ReviewIconSelection

    var body: some View {
        LabeledContent(model.title) {
            if case let .success(catalog) = ReviewIconCatalog.bundled,
               let current = catalog.selectedIcon(named: model.current)
            {
                Text(current.displayName)
            }
        }
    }
}
