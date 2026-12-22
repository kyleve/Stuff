import Foundation

/// Opaque IDs keep links free of checkout paths. The recording digest identifies an exact
/// sequence even if another run for the same case is later imported.
public struct ViewerSelection: Hashable, Codable, Sendable {
    public let target: String
    public let source: String?
    public let recording: String?
    public let state: Int?

    public init?(
        target: String,
        source: String? = nil,
        recording: String? = nil,
        state: Int? = nil,
    ) {
        func digest(_ value: String) -> Bool {
            value.utf8.count == 64 && value.utf8
                .allSatisfy { (48 ... 57).contains($0) || (97 ... 102).contains($0) }
        }
        guard digest(target), source.map(digest) ?? true, recording.map(digest) ?? true,
              (recording == nil) == (state == nil),
              state.map({ (1 ... Int(Int32.max)).contains($0) }) ?? true,
              source == nil || recording == nil else { return nil }
        self.target = target
        self.source = source
        self.recording = recording
        self.state = state
    }
}
