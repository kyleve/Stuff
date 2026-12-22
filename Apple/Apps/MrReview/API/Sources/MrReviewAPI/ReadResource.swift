import Foundation

/// Only these operations may travel as GET. Keep commands and large or private
/// user inputs in POST bodies. Targets are opaque review links, never Git paths.
public struct ReadResource: Sendable {
    public let path: [String]
    public let query: [URLQueryItem]

    public init?(_ operation: PullQuery) {
        var fields: [URLQueryItem] = []
        func add(_ name: String, _ value: String) {
            fields.append(URLQueryItem(name: name, value: value))
        }
        func target(_ read: PullRead) {
            let destination = PullDestination(
                id: read.id,
                registration: read.registration,
                comparison: read.comparison,
                fileID: read.fileID,
                side: nil,
                lines: nil,
            )
            add("target", destination.url.absoluteString)
        }

        switch operation {
            case let .inbox(.read(after)):
                path = ["inbox"]
                if let after {
                    add("after", after)
                }
            case .sources: path = ["repositories"]
            case .listings: path = ["pulls"]
            case .ruleVersion: path = ["rules", "version"]
            case .progress(.version): path = ["progress", "version"]
            case let .progress(.read(review)):
                path = ["progress"]
                add("target", review.url.absoluteString)
            case let .open(id), let .openCurrent(id):
                guard PullID.validRepository(id.repository), id.number > 0 else { return nil }
                let base = ["pulls"] + id.repository.split(separator: "/")
                    .map(String.init) + [String(id.number)]
                // A distinct path makes older services fail closed. A general
                // link must never treat an ordinary cached open as verification.
                if case .openCurrent = operation {
                    path = base + ["current"]
                } else {
                    path = base
                }
            case let .pinned(value):
                path = ["comparisons"]
                add("target", value.url.absoluteString)
            case let .viewers(pin, preview):
                path = ["comparisons", "viewers"]
                add("target", pin.url.absoluteString)
                add("preview", String(preview))
            case let .viewer(pin, targetID, preview):
                path = ["comparisons", "viewer"]
                add("target", pin.url.absoluteString)
                add("viewer", targetID)
                add("preview", String(preview))
            case let .files(value):
                path = ["comparisons", "files"]
                add("target", PullDestination(
                    id: value.id,
                    registration: value.registration,
                    comparison: value.comparison,
                    fileID: nil,
                    side: nil,
                    lines: nil,
                ).url.absoluteString)
                add("offset", String(value.offset))
            case let .patch(value, context):
                path = ["comparisons", "patch"]
                target(value)
                add("context", String(context))
            case let .image(value, side):
                path = ["comparisons", "image"]
                target(value)
                add("side", side.rawValue)
            case let .document(value, side):
                path = ["comparisons", "document"]
                target(value)
                add("side", side.rawValue)
            case let .documentAsset(value, side, assetID):
                path = ["comparisons", "document-asset"]
                target(value)
                add("side", side.rawValue)
                add("asset", assetID)
            case let .rules(value, preview):
                path = ["comparisons", "rules"]
                target(value)
                add("preview", String(preview))
            case let .code(value, .read):
                path = ["comparisons", "threads"]
                add("target", value.url.absoluteString)
            default: return nil
        }
        query = fields
    }

    public static func parse(path: [String], query: [URLQueryItem]) -> PullQuery? {
        var fields: [String: String] = [:]
        for item in query {
            guard let value = item.value, !value.isEmpty,
                  fields.updateValue(value, forKey: item.name) == nil else { return nil }
        }
        if path == ["inbox"], fields.keys.allSatisfy({ $0 == "after" }) {
            return .inbox(.read(after: fields["after"]))
        }
        if fields.isEmpty {
            switch path {
                case ["repositories"]: return .sources
                case ["pulls"]: return .listings
                case ["rules", "version"]: return .ruleVersion
                case ["progress", "version"]: return .progress(.version)
                default:
                    let fresh = path.count == 5 && path.last == "current"
                    guard path.count == 4 || fresh, path.first == "pulls",
                          let number = Int(path[3]), number > 0 else { return nil }
                    let repo = path[1] + "/" + path[2]
                    guard PullID.validRepository(repo) else { return nil }
                    let id = PullID(repository: repo, number: number)
                    return fresh ? .openCurrent(id) : .open(id)
            }
        }
        guard let raw = fields.removeValue(forKey: "target"),
              let url = URL(string: raw) else { return nil }
        if path == ["progress"], fields.isEmpty, let plan = ReviewDestination(url: url) {
            return .progress(.read(.plan(plan)))
        }
        guard let pin = PullDestination(url: url) else { return nil }
        if fields.isEmpty {
            switch path {
                case ["comparisons"]: return .pinned(pin)
                case ["comparisons", "threads"]: return .code(pin, .read)
                case ["progress"]: return .progress(.read(.pull(pin)))
                default: return nil
            }
        }
        if let preview = fields["preview"].flatMap(Bool.init) {
            if path == ["comparisons", "viewers"], fields.count == 1 {
                return .viewers(pin, preview: preview)
            }
            if path == ["comparisons", "viewer"], fields.count == 2,
               let targetID = fields["viewer"], targetID.utf8.count <= 256
            {
                return .viewer(pin, targetID: targetID, preview: preview)
            }
        }
        let documentAsset = path == ["comparisons", "document-asset"]
        guard fields.count == (documentAsset ? 2 : 1) else { return nil }
        if path == ["comparisons", "files"], let offset = fields["offset"].flatMap(Int.init),
           offset >= 0
        {
            return .files(PullPageRequest(
                id: pin.id,
                registration: pin.registration,
                comparison: pin.comparison,
                offset: offset,
            ))
        }
        guard let file = pin.fileID else { return nil }
        let read = PullRead(
            id: pin.id,
            registration: pin.registration,
            comparison: pin.comparison,
            fileID: file,
        )
        if path == ["comparisons", "patch"], let context = fields["context"].flatMap(Int.init) {
            return .patch(read, context: context)
        }
        if path == ["comparisons", "document"],
           let side = fields["side"].flatMap(PullSide.init(rawValue:))
        {
            return .document(read, side: side)
        }
        if documentAsset, let side = fields["side"].flatMap(PullSide.init(rawValue:)),
           let assetID = fields["asset"], assetID.utf8.count == 64,
           assetID.utf8.allSatisfy({ (48 ... 57).contains($0) || (97 ... 102).contains($0) })
        {
            return .documentAsset(read, side: side, assetID: assetID)
        }
        if path == ["comparisons", "image"],
           let side = fields["side"].flatMap(PullSide.init(rawValue:))
        {
            return .image(read, side: side)
        }
        if path == ["comparisons", "rules"], let preview = fields["preview"].flatMap(Bool.init) {
            return .rules(read, preview: preview)
        }
        return nil
    }
}

/// Opaque versions reveal no titles or targets. Replacing the process changes
/// every value so a client that missed hints will reconcile on its next check.
public struct ReviewVersions: Codable, Equatable, Sendable {
    public var plans = UUID()
    public var pulls = UUID()
    public var inbox = UUID()
    public var progress = UUID()
    public var rules = UUID()

    public init() {}
}
