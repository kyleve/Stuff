import CryptoKit
import Foundation
import MrReviewAPI

extension ReviewSession {
    public func pullViewers(
        _ review: PullReview,
        preview: Bool = false,
    ) async throws -> PullViewerIndex {
        let pin = review.viewerDestination
        do {
            return try await viewerResponse(
                .viewers(pin, preview: preview),
                key: .viewers(pin.comparison, preview: preview),
                registration: pin.registration,
                validate: { _ in true },
            )
        } catch ReviewClientError.server(404) where !preview {
            // Earlier paired services have no viewer route. The ordinary PR
            // and its offline sources still work when this optional read is absent.
            return PullViewerIndex(targets: [], warnings: [])
        }
    }

    public func pullViewer(
        _ review: PullReview,
        targetID: String,
        preview: Bool = false,
    ) async throws -> PullViewerManifest {
        let pin = review.viewerDestination
        let response: ViewerManifestResponse = try await viewerResponse(
            .viewer(pin, targetID: targetID, preview: preview),
            key: .viewer(pin.comparison, targetID: targetID, preview: preview),
            registration: pin.registration,
            validate: {
                $0.manifest.comparison == pin.comparison && $0.manifest.target.id == targetID
            },
        )
        return response.manifest
    }

    public func setProtocolViewerOverride(_ review: PullReview, enabled: Bool) async throws {
        let pin = review.viewerDestination
        let bytes = try await pullBytes(
            .setProtocolViewer(pin, enabled: enabled),
            registration: pin.registration,
        )
        guard try JSONDecoder().decode(Bool.self, from: bytes)
        else { throw ReviewClientError.invalidResponse }
        ruleRefresh = UUID()
    }

    public func personalViewers(_ file: ProgressTarget) async throws -> ProgressViewerOptions {
        guard case let .pull(pin) = file.review else { throw ReviewClientError.unavailable }
        return try await viewerResponse(
            .progress(.viewerOptions(file)),
            key: .personalViewers(file),
            registration: pin.registration,
            validate: { $0.target == file },
        )
    }

    public func personalViewer(
        _ file: ProgressTarget,
        choice: ProgressViewerChoice,
        side: PullSide,
    ) async throws -> PullViewerManifest {
        guard case let .pull(pin) = file.review else { throw ReviewClientError.unavailable }
        let identity = Data([choice.id, pin.comparison, side.rawValue].joined(separator: "\0").utf8)
        let expected = SHA256.hash(data: identity).map { String(format: "%02x", $0) }.joined()
        let response: ViewerManifestResponse = try await viewerResponse(
            .progress(.viewer(file, choiceID: choice.id, side: side)),
            key: .personalViewer(file, choiceID: choice.id, side: side),
            registration: pin.registration,
            validate: {
                $0.manifest.comparison == expected && $0.manifest.target.id == choice.target.id
            },
        )
        return response.manifest
    }

    /// Importing a checker run can add evidence to the same Git comparison.
    /// Revalidate online and reserve the saved response for a transport outage.
    private func viewerResponse<Value: Decodable & Sendable>(
        _ query: PullQuery,
        key: PullCacheKey,
        registration: UUID,
        validate: (Value) -> Bool,
    ) async throws -> Value {
        guard let grant else { throw ReviewClientError.unavailable }
        let epoch = generation
        try validPull(registration, epoch: epoch)
        let read = await store.beginPullRead()
        defer { Task { await store.finishPullRead(read) } }
        let bytes: Data
        do {
            bytes = try await pullBytes(query, registration: registration)
        } catch {
            try validPull(registration, epoch: epoch)
            guard offline(error), let cached = try await store.savedPull(
                key,
                scope: grant.scope,
                registration: registration,
            ) else { throw error }
            let value: Value = try await Self.decodeViewer(cached.bytes)
            try validPull(registration, epoch: epoch)
            guard validate(value) else { throw ReviewClientError.invalidResponse }
            return value
        }
        let value: Value = try await Self.decodeViewer(bytes)
        try validPull(registration, epoch: epoch)
        guard validate(value) else { throw ReviewClientError.invalidResponse }
        try await store.savePull(
            bytes,
            key: key,
            scope: grant.scope,
            registration: registration,
            read: read,
        )
        try validPull(registration, epoch: epoch)
        return value
    }

    @concurrent private static func decodeViewer<Value: Decodable & Sendable>(
        _ bytes: Data,
    ) async throws -> Value {
        try JSONDecoder().decode(Value.self, from: bytes)
    }
}

/// Read the shared envelope before decoding a renderer-specific body. A newer renderer
/// can change that body and still give this app an identifiable, readable summary.
private struct ViewerManifestResponse: Decodable, Sendable {
    let manifest: PullViewerManifest

    private enum Keys: String, CodingKey {
        case format
        case viewer
        case target
        case comparison
        case title
        case summary
        case sources
    }

    init(from decoder: any Decoder) throws {
        let fields = try decoder.container(keyedBy: Keys.self)
        let format = try fields.decode(Int.self, forKey: .format)
        let viewer = try fields.decode(String.self, forKey: .viewer)
        let target = try fields.decode(PullViewerTarget.self, forKey: .target)
        guard format > 0, !viewer.isEmpty, viewer == target.viewer else {
            throw ReviewClientError.invalidResponse
        }
        if format == 1, viewer == "tla" {
            manifest = try PullViewerManifest(from: decoder)
            return
        }
        let comparison = try fields.decode(String.self, forKey: .comparison)
        let title = try fields.decode(String.self, forKey: .title)
        let summary = try fields.decode(String.self, forKey: .summary)
        guard title.utf8.count <= 4096, summary.utf8.count <= 64 * 1024 else {
            throw ReviewClientError.invalidResponse
        }
        manifest = PullViewerManifest(
            format: format,
            viewer: viewer,
            comparison: comparison,
            target: target,
            title: title,
            summary: summary,
            old: nil,
            new: nil,
            changes: [],
            sources: Self.readableSources(fields),
            warnings: [],
        )
    }

    /// A future format may change its source coordinates too. Keep independently readable
    /// excerpts and leave the shared summary usable if any source becomes unrecognizable.
    private static func readableSources(_ fields: KeyedDecodingContainer<Keys>)
        -> [PullViewerSource]
    {
        guard var array = try? fields.nestedUnkeyedContainer(forKey: .sources) else { return [] }
        var sources = [PullViewerSource]()
        var seen = Set<String>()
        // At most one MiB of excerpt text can enter the fallback reader.
        while !array.isAtEnd, array.currentIndex < 128 {
            guard let decoder = try? array.superDecoder() else { break }
            guard let source = try? PullViewerSource(from: decoder),
                  hex(source.id, count: 64), hex(source.revision, count: 40),
                  source.text.utf8.count <= 8192, source.path.utf8.count <= 4096,
                  !source.path.isEmpty, source.path.utf8.allSatisfy({ $0 >= 32 && $0 != 127 }),
                  source.path.split(separator: "/", omittingEmptySubsequences: false)
                      .allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }),
                  source.lines
                      .map({ $0.lowerBound > 0 && $0.upperBound <= Int(Int32.max) }) ?? true,
                  seen.insert(source.id).inserted else { continue }
            // This client can show a pinned excerpt. It cannot interpret an unknown renderer’s
            // assertion that the excerpt is an actionable location in the PR.
            sources.append(.init(
                id: source.id,
                side: source.side,
                revision: source.revision,
                path: source.path,
                lines: source.lines,
                fileID: nil,
                text: source.text,
            ))
        }
        return sources
    }

    private static func hex(_ value: String, count: Int) -> Bool {
        value.utf8.count == count && value.utf8.allSatisfy {
            (48 ... 57).contains($0) || (97 ... 102).contains($0)
        }
    }
}

extension PullReview {
    fileprivate var viewerDestination: PullDestination {
        PullDestination(
            id: metadata.summary.id,
            registration: repository.registration,
            comparison: diff.id,
            fileID: nil,
            side: nil,
            lines: nil,
        )
    }
}
