import MrReviewCore
import SwiftUI

struct ConnectionSettings: View {
    let session: ReviewSession
    let focus: SettingsRoute
    let forget: () async throws -> Void

    var body: some View {
        SettingsFocusScope(route: focus) {
            Form {
                Section("Full owner access") {
                    if let endpoint = session.endpoint {
                        Text(verbatim: endpoint.absoluteString).textSelection(.enabled)
                    }
                    ConnectionStatus(session: session)
                }
                SavedTextLink()
                Section {
                    ForgetMacButton(session: session, forget: forget)
                } footer: {
                    Text(
                        "Forgetting this Mac removes local data. To revoke this device, run `./mr-review devices` and `./mr-review revoke ID` on the Mac.",
                    )
                }
            }
        }
        .navigationTitle("Connection")
        .navigationBarTitleDisplayMode(.inline)
    }
}
