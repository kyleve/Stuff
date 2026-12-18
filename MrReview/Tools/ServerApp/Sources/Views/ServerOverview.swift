import SFSafeSymbols
import SwiftUI

extension Color {
    // Against a light window, the system green and orange alone wash out at caption size.
    static let serverReady = Color.green.mix(with: .primary, by: 0.42)
    static let serverWarning = Color.orange.mix(with: .primary, by: 0.47)
}

struct ServerOverview: View {
    let model: ServerModel

    var body: some View {
        ServerHeader(model: model)
        ServerGroup(title: "Connections") {
            ServerRow(symbol: .booksVertical, title: "Review library", detail: model.summary) {
                ConnectionState(model.isServing ? "Readable" : nil)
            }
            PrivateAccessRow(model: model)
            GitHubSummary(model: model)
        }
        ServerActivity(model: model, recent: true)
    }
}

private struct PrivateAccessRow: View {
    let model: ServerModel

    var body: some View {
        ServerRow(symbol: .network, title: "Tailscale", detail: description) {
            if let address = model.address, model.socketReady {
                CopyAddressButton(address: address)
            } else {
                Button("View Settings") { model.page = .settings }
            }
        }
    }

    private var description: String {
        if model.address != nil, !model.socketReady {
            return "Private socket unavailable"
        }
        if model.address != nil {
            return "Private address on your tailnet"
        }
        return model.isServing ? "No private address configured" : "Server offline"
    }
}

private struct GitHubSummary: View {
    let model: ServerModel

    var body: some View {
        ServerRow(symbol: .arrowTriangleheadBranch, title: "GitHub", detail: summary) {
            if model.repositories?.isEmpty == true {
                Text("Off").font(.callout).foregroundStyle(.secondary)
            } else if model.repositories?.contains(where: \.hasIssue) == true {
                Button("Review Issues") { model.page = .library }
            } else {
                ConnectionState(status)
            }
        }
    }

    private var summary: String {
        guard let repositories = model.repositories else { return "Pull request discovery" }
        if repositories.isEmpty {
            return "No repositories enabled"
        }
        if repositories.count == 1, let repository = repositories.first {
            return repository.name
        }
        return "\(repositories.count.formatted()) repositories"
    }

    private var status: String? {
        guard let repositories = model.repositories, !repositories.isEmpty else { return nil }
        return repositories.allSatisfy { $0.checkedAt != nil } ? "Checked" : "Enabled"
    }
}

struct ConnectionState: View {
    let label: String?

    init(_ label: String?) {
        self.label = label
    }

    var body: some View {
        if let label {
            Label(label, systemSymbol: .checkmarkCircle)
                .foregroundStyle(Color.serverReady)
                .font(.callout.weight(.medium))
        } else {
            Text("Unavailable").font(.callout).foregroundStyle(.secondary)
        }
    }
}
