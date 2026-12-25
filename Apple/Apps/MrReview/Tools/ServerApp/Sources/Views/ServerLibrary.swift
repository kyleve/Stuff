import SFSafeSymbols
import SwiftUI

struct ServerLibrary: View {
    let model: ServerModel

    var body: some View {
        ServerGroup(title: "Plan sources") {
            ServerRow(symbol: .folder, title: model.libraryName, detail: model.libraryPath) {
                ConnectionState(model.isServing ? "Readable" : nil)
            }
            .textSelection(.enabled)
            ServerRow(symbol: .booksVertical, title: "Library", detail: model.summary) {
                EmptyView()
            }
        }
        ServerGroup(title: "Pull requests") {
            if let repositories = model.repositories {
                if repositories.isEmpty {
                    Text("No repositories enabled.")
                }
                ForEach(repositories) { repository in
                    RepositoryRow(repository: repository)
                }
            } else {
                Text("Repository information is unavailable.")
            }
        }
    }
}

private struct RepositoryRow: View {
    let repository: ServerRepository

    var body: some View {
        ServerRow(symbol: .arrowTriangleheadBranch, title: repository.name, detail: lastCheck) {
            if repository.hasIssue {
                Label("Check failed", systemSymbol: .exclamationmarkTriangle)
                    .foregroundStyle(Color.serverWarning)
            } else {
                ConnectionState("Enabled")
            }
        }
    }

    private var lastCheck: String {
        guard let date = repository.checkedAt else { return "Waiting for the first check" }
        return "Last checked \(date.formatted(date: .abbreviated, time: .shortened))"
    }
}

extension ServerModel {
    var summary: String {
        guard let planCount else { return libraryName }
        return planCount == 1 ? "1 plan in \(libraryName)" : "\(planCount.formatted()) plans in \(libraryName)"
    }
}
