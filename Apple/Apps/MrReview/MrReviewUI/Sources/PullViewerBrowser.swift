import Foundation
import MrReviewAPI
import MrReviewCore
import Observation

@MainActor struct PullViewerService {
    let index: (Bool) async throws -> PullViewerIndex
    let manifest: (String, Bool) async throws -> PullViewerManifest

    let override: (Bool) async throws -> Void

    static func live(_ session: ReviewSession, review: PullReview) -> Self {
        .init(
            index: { try await session.pullViewers(review, preview: $0) },
            manifest: { try await session.pullViewer(review, targetID: $0, preview: $1) },
            override: { try await session.setProtocolViewerOverride(review, enabled: $0) },
        )
    }
}

@MainActor @Observable final class PullViewerBrowser {
    struct Presentation: Identifiable {
        let target: PullViewerTarget
        let preview: Bool
        let initial: ViewerSelection?
        var id: String {
            target.id
        }
    }

    let service: PullViewerService
    private(set) var targets = [PullViewerTarget]()
    private(set) var warnings = [String]()
    private(set) var indexIssue: String?
    private(set) var protocolOverride = false
    private(set) var saving = false
    private(set) var files: [String: [PullViewerTarget]] = [:]
    var preview = false
    var presented: Presentation?
    var selection: ViewerSelection?
    var pending: ViewerSelection?
    var openSource: PullViewerSource?
    var composeAfterDismiss: (@MainActor () -> Void)?
    private var previous: [String: ViewerSelection] = [:]
    @ObservationIgnored private var request = UUID()

    init(_ service: PullViewerService, initial: ViewerSelection?) {
        self.service = service
        pending = initial
    }

    func refresh() async {
        let token = UUID()
        request = token
        let requestedPreview = preview
        do {
            let value = try await service.index(requestedPreview)
            guard !Task.isCancelled, token == request, requestedPreview == preview else { return }
            targets = value.targets
            protocolOverride = value.protocolOverride
            files = [:]
            for target in targets where target.kind == .file {
                for id in target.fileIDs {
                    files[id, default: []].append(target)
                }
            }
            warnings = value.warnings
            indexIssue = nil
            if let link = pending {
                if let target = targets.first(where: { $0.id == link.target }) {
                    show(target, initial: link)
                } else {
                    indexIssue = "The linked visualization is unavailable for this comparison."
                }
                pending = nil
            }
        } catch {
            guard !Task.isCancelled, token == request, requestedPreview == preview else { return }
            targets = []
            files = [:]
            warnings = []
            let routine = pending == nil && !preview
            pending = nil
            // Older mini builds reject an unknown PullQuery at decoding (400), or
            // return 404 for an absent endpoint. Keep their ordinary diff usable.
            let unsupported = switch error as? ReviewClientError {
                case .server(400), .server(404): true
                default: false
            }
            indexIssue = routine && unsupported ? nil : explanation(error)
        }
    }

    func show(_ target: PullViewerTarget, initial: ViewerSelection? = nil) {
        guard targets.contains(where: { $0.id == target.id }) else { return }
        let start = initial ?? previous[target.id]
        selection = nil
        presented = Presentation(target: target, preview: preview, initial: start)
    }

    func selected(_ value: ViewerSelection?) {
        guard let value, !preview, presented?.target.id == value.target else { return }
        selection = value
        previous[value.target] = value
    }

    func setOverride(_ enabled: Bool) async {
        guard !saving, !preview else { return }
        saving = true
        defer { saving = false }
        do {
            try await service.override(enabled)
            try Task.checkCancellation()
            await refresh()
        } catch {
            if !Task.isCancelled {
                indexIssue = explanation(error)
            }
        }
    }

    func changePreview() {
        preview.toggle()
        files = [:]
        targets = []
        warnings = []
        indexIssue = nil
    }
}
