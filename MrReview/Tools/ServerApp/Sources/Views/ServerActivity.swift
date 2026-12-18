import SFSafeSymbols
import SwiftUI

struct ServerActivity: View {
    let model: ServerModel
    let recent: Bool

    var body: some View {
        ServerGroup(title: recent ? "Recent activity" : "This session") {
            if model.activity.isEmpty {
                Text("No events in this session yet.").foregroundStyle(.secondary)
            }
            ForEach(model.activity.prefix(recent ? 2 : model.activity.count)) { event in
                ServerRow(symbol: .clock, title: event.title, detail: recent ? nil : event.detail) {
                    Text(event.date, format: .dateTime.hour().minute().second())
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .fixedSize()
                        .help(event.date.formatted())
                }
            }
            if recent, model.activity.count > 2 {
                HStack {
                    Button("View Activity") { model.page = .activity }
                        .buttonStyle(.link)
                    Spacer()
                }
            }
        }
    }
}
