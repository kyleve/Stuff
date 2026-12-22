import Foundation

/// One independently captured TLC run. Input digests are relative to the model folder.
public struct ProtocolEvidence: Codable, Hashable, Sendable {
    public let version: Int
    public let revision: String
    public let folder: String
    public let module: String
    public let inputs: [String: String]
    public let tools: [String: String]
    public let generatedSHA256: String
    public let complete: Bool
    public fileprivate(set) var cases: [ProtocolRun]
}

public struct ProtocolRun: Codable, Hashable, Sendable {
    public let name: String
    public let config: String
    public let outcome: String
    public let expected: String
    public let matchedExpectation: Bool
    public let property: String?
    public let steps: [ProtocolState]
    public let generated: Int?
    public let distinct: Int?
    public let depth: Int?
    public let logSHA256: String
    public let observerInputs: [String: String]?
    public let detail: String?
    public let excerpt: String?
}

public struct ProtocolState: Codable, Hashable, Sendable {
    public let number: Int
    public let action: String
    public let actor: String?
    public let values: [String: String]
    public let changed: [String]
    public let sourceLine: Int?
    public let generatedLine: Int?
    public let loopTo: Int?
    public let stuttering: Bool
}

extension PullViewerManifest {
    /// A model folder may also contain unrelated modules. Offer playback only
    /// where the selected source actually contributed to this run.
    public mutating func includeEvidence(_ record: ProtocolEvidence) {
        let prefix = record.folder.isEmpty ? "" : record.folder + "/"
        let module = prefix + record.module
        guard [old, new].compactMap(\.self).contains(where: { snapshot in
            snapshot.revision == record.revision && snapshot.inputs.contains {
                $0.role == "Module" && $0.path.utf8.elementsEqual(module.utf8)
                    && $0.digest == record.inputs[record.module]
            }
        }) else { return }

        var selected = record
        if target.kind == .file, target.path.hasSuffix(".cfg") {
            guard let config = record.inputs.keys.first(where: {
                (prefix + $0).utf8.elementsEqual(target.path.utf8)
            }) else { return }
            selected.cases = record.cases.filter { $0.config.utf8.elementsEqual(config.utf8) }
        }
        if !evidence.contains(selected) {
            evidence.append(selected)
        }
    }
}
