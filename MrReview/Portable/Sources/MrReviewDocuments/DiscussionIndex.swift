import Foundation
import MrReviewAPI

struct GuidanceReference: Codable, Equatable {
    let noteID: String
    let eventID: String
    let byteCount: Int
    let digest: String
}

struct DiscussionSend {
    let event: DiscussionEvent
    let recordID: String
    let draftID: String
    let versionID: String

    init?(_ event: DiscussionEvent, recordID: String) {
        guard case let .post(_, _, _, draft, version, _, _) = event.action else { return nil }
        self.event = event
        self.recordID = recordID
        draftID = draft
        versionID = version
    }

    func sameDestination(as other: DiscussionSend) throws -> Bool {
        guard case let .post(anchor, _, _, _, _, thread, opening) = event.action,
              case let .post(previous, _, _, _, _, destination, period) = other.event.action
        else { return false }
        return try discussionJSON(anchor) == discussionJSON(previous) && thread == destination &&
            opening == period
            && discussionJSON(event.actor) == discussionJSON(other.event.actor)
    }
}

struct DiscussionIndex {
    let series: String
    let root: FileTree
    private(set) var files: [String: DiscussionFile] = [:]
    private(set) var operations: [String: String] = [:]
    private(set) var drafts: [String: DiscussionSend] = [:]
    private(set) var versions: [String: DiscussionSend] = [:]
    private(set) var issues: [String] = []
    private(set) var evidence: Set<String> = []
    private(set) var unreferencedEvidence: Set<String> = []
    private var byteCount = 0

    init(root: FileTree, series: String) throws {
        self.root = root
        self.series = series
        guard try root.exists("review", directory: false) else { return }
        let review = try root.directory("review")
        for folder in ["threads", "guidance"] where try review.exists(folder, directory: false) {
            let directory = try review.directory(folder)
            for name in try directory.children() {
                do {
                    let id = String(name.dropLast(3))
                    guard name == id + ".md", files[id] == nil, files.count < 4096 else {
                        throw DiscussionError.damaged("Unexpected or duplicate record.")
                    }
                    let bytes = try directory.read(
                        name,
                        limit: min(SeriesMap.maxFile, SeriesMap.maxSeries - byteCount),
                    )
                    let file = try DiscussionFile(
                        series: series,
                        id: id,
                        isNote: folder == "guidance",
                        bytes: bytes,
                    )
                    byteCount += bytes.count
                    for event in file.record.events {
                        try index(event, recordID: id)
                        if let asset = event.context?.asset {
                            if !evidence.contains(asset.digest) {
                                let bytes = try Self.evidenceBytes(root: root, digest: asset.digest)
                                guard bytes.count == asset.byteCount
                                else { throw DiscussionError.damaged("Figure length changed.") }
                            }
                            evidence.insert(asset.digest)
                        }
                    }
                    files[id] = file
                } catch {
                    issues.append("review/\(folder)/\(name) — \(error.localizedDescription)")
                }
            }
        }
        for id in files.keys.sorted() {
            guard let file = files[id] else { continue }
            for event in file.record.events {
                do { try verifyLinks(event, recordID: id) }
                catch { issues.append("\(file.record.path) — \(error.localizedDescription)") }
            }
        }
        if try review.exists("evidence", directory: false) {
            for name in try review.directory("evidence").children() {
                let digest = String(name.dropLast(7))
                do {
                    guard name == digest + ".source"
                    else { throw DiscussionError.damaged("Unexpected evidence file.") }
                    if !evidence.contains(digest) {
                        _ = try Self.evidenceBytes(root: root, digest: digest)
                        unreferencedEvidence.insert(digest)
                    }
                } catch { issues.append("review/evidence/\(name) — \(error.localizedDescription)") }
            }
        }
    }

    static func evidenceBytes(root: FileTree, digest: String) throws -> Data {
        guard digest.utf8.count == 64, digest.allSatisfy({ $0.isASCII && $0.isHexDigit }) else {
            throw DiscussionError.invalid("Invalid evidence digest.")
        }
        let bytes = try root.read("review/evidence/\(digest).source", limit: SeriesMap.maxFile)
        guard Identity.digest(bytes) == digest
        else { throw DiscussionError.damaged("Preserved figure changed.") }
        return bytes
    }

    private mutating func index(_ event: DiscussionEvent, recordID: String) throws {
        guard operations.updateValue(recordID, forKey: event.id) == nil else {
            throw DiscussionError.damaged("Duplicate operation ID.")
        }
        guard let send = DiscussionSend(event, recordID: recordID) else {
            guard event.follows == nil
            else { throw DiscussionError.damaged("Unexpected follow-up reference.") }
            return
        }
        guard versions[send.versionID] == nil,
              event.follows == drafts[send.draftID]?.event.id
        else {
            throw DiscussionError.damaged("Invalid shared send history.")
        }
        if let prior = drafts[send.draftID] {
            guard prior.recordID == recordID, try prior.sameDestination(as: send) else {
                throw DiscussionError.damaged("One draft cannot change destination.")
            }
        }
        drafts[send.draftID] = send
        versions[send.versionID] = send
    }

    func verifyLinks(_ event: DiscussionEvent, recordID: String) throws {
        switch event.action {
            case let .guide(_, _, _, _, _, message?, _, _, _):
                guard let id = operations[message], let file = files[id], !file.record.isNote,
                      let source = file.record.events.first(where: { $0.id == message }),
                      source.action.text != nil
                else {
                    throw DiscussionError
                        .invalid("Choose an existing discussion message to promote.")
                }
                switch source.action {
                    case .post, .reply: break
                    default: throw DiscussionError.invalid("Only messages can be promoted.")
                }
            case let .withdraw(_, _, _, replacement?):
                guard replacement != recordID, files[replacement]?.record.isNote == true else {
                    throw DiscussionError
                        .invalid("Choose a different existing note as the replacement.")
                }
            default: break
        }
    }

    func requireValid() throws {
        guard issues.isEmpty else { throw DiscussionError.damaged(issues.joined(separator: "\n")) }
    }

    func checkCapacity(_ file: DiscussionFile) throws {
        // Reserve 2 MiB for digest fields and up to 16,384 unreferenced evidence
        // names. Never acknowledge a write that would strand the reader.
        let budget = files.values.reduce(file.responseBudget) { total, current in
            total + (current.record.id == file.record.id ? 0 : current.responseBudget)
        }
        guard budget + 2 * 1024 * 1024 <= ReviewDiscussion.responseByteLimit else {
            throw DiscussionError
                .invalid(
                    "This review would exceed the reader response limit. Keep the input and shorten it.",
                )
        }
        guard byteCount - (files[file.record.id]?.bytes.count ?? 0) + file.bytes.count <= SeriesMap
            .maxSeries,
            files.count < 4096 || files[file.record.id] != nil
        else {
            throw DiscussionError.invalid("Discussion exceeds 64 MiB or 4,096 records.")
        }
    }

    var sortedFiles: [DiscussionFile] {
        files.keys.sorted().compactMap { files[$0] }
    }

    func digest(notes: Bool) -> String {
        Identity
            .key(sortedFiles.filter { $0.record.isNote == notes }.map { Identity.digest($0.bytes) }
                + issues + unreferencedEvidence.sorted())
    }

    var references: [GuidanceReference] {
        sortedFiles.compactMap { file in
            guard file.record.isNote, let latest = file.record.events.last else { return nil }
            return GuidanceReference(
                noteID: file.record.id,
                eventID: latest.id,
                byteCount: file.bytes.count,
                digest: Identity.digest(file.bytes),
            )
        }
    }

    /// Named history authenticates just the captured prefix. A later addition
    /// (even a broken one) must not change what was known at capture time.
    static func captured(
        _ references: [GuidanceReference],
        root: FileTree,
        series: String,
    ) throws -> [DiscussionRecord] {
        guard references.map(\.noteID) == Set(references.map(\.noteID)).sorted() else {
            throw DiscussionError.damaged("Invalid captured note order or duplicate.")
        }
        var remaining = SeriesMap.maxSeries
        return try references.map { reference in
            let id = reference.noteID
            guard RevisionEntry.validID(id), reference.byteCount > 0,
                  reference.byteCount <= remaining
            else {
                throw DiscussionError.damaged("Invalid guidance reference.")
            }
            remaining -= reference.byteCount
            let bytes = try root.read("review/guidance/\(id).md", limit: SeriesMap.maxFile)
                .prefix(reference.byteCount)
            guard bytes.count == reference.byteCount,
                  Identity.digest(bytes) == reference.digest
            else {
                throw DiscussionError.damaged("Changed captured guidance \(id).")
            }
            let file = try DiscussionFile(series: series, id: id, isNote: true, bytes: bytes)
            guard file.record.events.last?.id == reference.eventID else {
                throw DiscussionError.damaged("Captured note version changed.")
            }
            for event in file.record.events {
                if let asset = event.context?.asset {
                    guard try evidenceBytes(root: root, digest: asset.digest).count == asset
                        .byteCount
                    else {
                        throw DiscussionError.damaged("Changed captured figure.")
                    }
                }
            }
            return file.record
        }
    }
}
