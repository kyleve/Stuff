import SFSafeSymbols
import SwiftUI
import WhereCore

struct RegionWelcomeScopeSection: View {
    @Bindable var draft: RegionsSettingsDraft

    var body: some View {
        Section {
            Picker(selection: $draft.welcomeScope) {
                Text(.settingsRegionsWelcomeScopeAll).tag(RegionWelcomeScope.all)
                Text(.settingsRegionsWelcomeScopeTracked).tag(RegionWelcomeScope.tracked)
                Text(.settingsRegionsWelcomeScopeNone).tag(RegionWelcomeScope.none)
            } label: {
                Label(String(localized: .settingsRegionsWelcomeTitle), systemSymbol: .sparkles)
            }
            .settingsRow(RegionsSettingsView.Item.welcome)
            #if DEBUG
                RegionWelcomeResetButton(draft: draft)
            #endif
        } footer: {
            Text(.settingsRegionsWelcomeFooter)
        }
    }
}

#if DEBUG
    private struct RegionWelcomeResetButton: View {
        let draft: RegionsSettingsDraft

        var body: some View {
            Button { draft.resetsWelcomeCard = true } label: {
                Label(
                    String(localized: .settingsRegionsWelcomeResetTitle),
                    systemSymbol: draft.resetsWelcomeCard ? .checkmark : .arrowCounterclockwise,
                )
            }
            .disabled(draft.welcomeScope == .none || draft.resetsWelcomeCard)
            .settingsRow(RegionsSettingsView.Item.resetWelcome)
        }
    }
#endif

#if DEBUG
    #Preview {
        Form { RegionWelcomeScopeSection(draft: RegionsSettingsDraft(
            existing: [],
            welcomeScope: .all,
        )) }
    }
#endif
