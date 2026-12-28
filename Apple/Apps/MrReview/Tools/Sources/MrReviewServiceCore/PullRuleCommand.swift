import Foundation
import MrReviewAPI
import MrReviewDocuments

struct CandidateRule: Sendable {
    let content: Data?

    static let limit = 256 * 1024

    /// Use an array so two Git names with different byte spellings can coexist.
    /// An explicit removal is distinct from replacing a file with empty text.
    static func decode(_ bytes: Data) throws -> [Data: CandidateRule] {
        guard bytes.count <= limit,
              let edits = try JSONSerialization.jsonObject(with: bytes) as? [[String: Any]],
              (1 ... 64).contains(edits.count) else { throw Access.invalid }
        var result = [Data: CandidateRule]()
        for edit in edits {
            guard edit.count == 2, let path = edit["path"] as? String,
                  PullRules.isConfigurationPath(path), result[Data(path.utf8)] == nil
            else { throw Access.invalid }
            if let text = edit["content"] as? String {
                let bytes = Data(text.utf8)
                guard bytes.count <= 65536 else { throw Access.invalid }
                do { try PullRules.validateConfiguration(path: path, data: bytes) }
                catch { throw HostProblem("Invalid candidate settings at \(path). \(error)") }
                result[Data(path.utf8)] = CandidateRule(content: bytes)
            } else {
                guard let remove = edit["remove"] as? NSNumber,
                      CFGetTypeID(remove) == CFBooleanGetTypeID(),
                      remove.boolValue else { throw Access.invalid }
                result[Data(path.utf8)] = CandidateRule(content: nil)
            }
        }
        return result
    }
}

enum PullRuleCommand: Codable, Sendable {
    case explain(PullDestination)
    case preview(PullDestination, base: String, candidate: Data?)

    init(_ args: [String], input: FileHandle = .standardInput) throws {
        guard args.count >= 3, let url = URL(string: args[2]),
              let target = PullDestination(url: url) else { throw Access.invalid }
        if args[1] == "explain", args.count == 3, target.fileID != nil {
            self = .explain(target)
            return
        }
        guard args[1] == "preview", args.count >= 5, args[3] == "--base", PullGit.isHex(
            args[4],
            length: 40,
        ) else { throw Access.invalid }
        if args.count == 6, args[5] == "--head" {
            self = .preview(target, base: args[4], candidate: nil)
            return
        }
        guard args.count == 5 else { throw Access.invalid }
        var data = Data()
        while let bytes = try input.read(upToCount: 65536), !bytes.isEmpty {
            guard data.count + bytes.count <= CandidateRule.limit else { throw Access.invalid }
            data.append(bytes)
        }
        self = .preview(target, base: args[4], candidate: data)
    }
}

private struct RuleExplanation: Encodable {
    let url: URL
    let comparison: String
    let result: PullRuleResult
}

private struct CandidatePreview: Encodable {
    let url: URL
    let comparison: String
    let base: String
    let candidate: String
    let overridesExcluded = true
    let preview: PullRulePreview
}

extension PullFiles {
    func validateExample(_ destination: PullDestination, pin: PinnedPull) throws {
        guard let fileID = destination.fileID else {
            guard destination.side == nil, destination.lines == nil else { throw Access.invalid }
            return
        }
        guard let file = pin.diff.files.first(where: { $0.id == fileID })
        else { throw Access.missing }
        guard let side = destination.side else {
            guard destination.lines == nil else { throw Access.invalid }
            return
        }
        guard let blob = file[side] else { throw Access.missing }
        if let range = destination.lines {
            let bytes = try git.bytes(blob.oid, limit: PullGit.maxTextBytes)
            let count = bytes.count { $0 == 10 } + (bytes.last == nil || bytes.last == 10 ? 0 : 1)
            guard !bytes.contains(0), String(data: bytes, encoding: .utf8) != nil,
                  range.lowerBound > 0, range.upperBound <= count else { throw Access.invalid }
        }
    }
}

extension Library {
    func performRules(_ command: PullRuleCommand) async throws -> Data {
        let destination: PullDestination = switch command {
            case let .explain(target), let .preview(target, _, _): target
        }
        let id = destination.id
        let source = try pullSource(id: id, token: nil)
        guard source.registration == destination.registration else { throw Access.stale }
        let pin = try await checkedPull(id, source, nil) { files in
            let pin = try files.read(destination.comparison, id: id)
            try files.validateExample(destination, pin: pin)
            return pin
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let bytes: Data
        switch command {
            case .explain:
                guard let fileID = destination.fileID else { throw Access.invalid }
                let target = PullRead(
                    id: id,
                    registration: source.registration,
                    comparison: destination.comparison,
                    fileID: fileID,
                )
                let result = try await explainRules(target, source: source)
                bytes = try encoder.encode(RuleExplanation(
                    url: destination.url,
                    comparison: destination.comparison,
                    result: result,
                ))
            case let .preview(_, base, candidate):
                guard base == pin.diff.base else { throw Access.stale }
                let summary = try await preview(
                    pin,
                    source: source,
                    token: nil,
                    candidate: candidate.map(CandidateRule.decode),
                )
                bytes = try encoder.encode(CandidatePreview(
                    url: destination.url,
                    comparison: destination.comparison,
                    base: base,
                    candidate: candidate.map(digest) ?? pin.diff.head,
                    preview: summary,
                ))
        }
        let current = try await ruleStatus(id: id, source: source, token: nil, fresh: true)
        guard current.summary == pin.metadata.summary else { throw Access.stale }
        return bytes
    }
}
