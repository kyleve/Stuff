import SFSafeSymbols
import SwiftUI

struct ServerDetail: View {
    let model: ServerModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let issue = model.issue {
                    Label(issue, systemSymbol: .exclamationmarkTriangle)
                        .foregroundStyle(Color.serverWarning)
                        .fixedSize(horizontal: false, vertical: true)
                }
                switch model.page {
                    case .overview: ServerOverview(model: model)
                    case .library: ServerLibrary(model: model)
                    case .devices: ServerDevices(model: model)
                    case .storage: ServerStorage(model: model)
                    case .settings: ServerSettings(model: model)
                    case .activity: ServerActivity(model: model, recent: false)
                }
            }
            .frame(maxWidth: 700, alignment: .leading)
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            .frame(maxWidth: .infinity)
        }
        .background(Color.primary.opacity(0.025))
        .id(model.page)
    }
}

struct ServerRow<Trailing: View>: View {
    let symbol: SFSymbol
    let title: String
    let detail: String?
    @ViewBuilder let trailing: Trailing

    var body: some View {
        HStack(spacing: 12) {
            Image(systemSymbol: symbol)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 20)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).fontWeight(.medium)
                if let detail {
                    Text(detail).font(.callout).foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing.fixedSize(horizontal: true, vertical: false)
        }
        .accessibilityElement(children: .contain)
    }
}
