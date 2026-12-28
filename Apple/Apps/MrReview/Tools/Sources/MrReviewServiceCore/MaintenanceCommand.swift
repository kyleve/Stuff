import Foundation
import MrReviewDocuments

enum MaintenanceCommand: Codable, Sendable {
    case status(String)
    case pause(String)
    case resume(String, UUID)

    init(_ args: [String]) throws {
        guard args.count >= 3 else { throw Access.invalid }
        let parts = args[2].split(separator: "/", omittingEmptySubsequences: false)
        guard parts.count == 2, parts[0] == "Plans", !parts[1].isEmpty else { throw Access.invalid }
        let series = String(parts[1])
        switch args[1] {
            case "status" where args.count == 3: self = .status(series)
            case "pause" where args.count == 3: self = .pause(series)
            case "resume" where args.count == 5 && args[3] == "--pause":
                guard let id = UUID(uuidString: args[4]) else { throw Access.invalid }
                self = .resume(series, id)
            default: throw Access.invalid
        }
    }

    private struct Status: Encodable {
        let paused: Bool
        let pauseID: UUID?

        init(_ id: UUID?) {
            paused = id != nil
            pauseID = id
        }
    }

    func perform(_ documents: PlanLibrary) throws -> Data {
        do {
            let status: Status
            switch self {
                case let .status(series): status = try Status(documents
                        .maintenanceID(series: series))
                case let .pause(series): status = try Status(documents.pause(series: series))
                case let .resume(series, id):
                    try documents.resume(series: series, pauseID: id)
                    status = Status(nil)
            }
            return try JSONEncoder().encode(status)
        } catch {
            throw HostProblem(
                "Maintenance could not finish. Inspect status before continuing. \(error.localizedDescription)",
            )
        }
    }
}
