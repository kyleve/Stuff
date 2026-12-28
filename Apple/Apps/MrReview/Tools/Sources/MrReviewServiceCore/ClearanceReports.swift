import Darwin
import Foundation
import MrReviewAPI
import MrReviewDocuments

private struct SavedReport: Codable {
    let report: ReviewClearance
    let registration: String
    let fingerprint: String
    let sources: [String: String]
    let staged: String
    let claims: String
    let head: String
    let proof: String?
    let observedDigest: String?
}

private struct Watch: Codable {
    let series: String
    let request: ReviewRequest
}

/// Only the trusted checkout command can configure remote checks. The paired
/// endpoint reads a dated result and never supplies a repository or gh input.
struct ClearanceFiles {
    let home: URL
    let series: String
    var directory: URL {
        home.appending(path: "clearance")
    }

    func url(_ kind: String) -> URL {
        directory.appending(path: digest(Data(series.utf8)) + "." + kind)
    }

    private func save(_ value: some Encodable, as kind: String) throws {
        try Installation.secureDirectory(home)
        try Installation.secureDirectory(directory)
        try reviewJSON(value).write(to: url(kind), options: .atomic)
    }

    /// Polling and an explicit check can overlap in separate processes. Do
    /// not let an older response overwrite a newer failure or a stopped watch.
    /// This private lock never blocks posting or resolving a discussion.
    func exclusive<T>(_ body: () throws -> T) throws -> T {
        try Installation.secureDirectory(home)
        try Installation.secureDirectory(directory)
        let fd = Darwin.open(url("lock").path, O_RDWR | O_CREAT | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { throw Access.unavailable }
        defer { close(fd) }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0
        else { throw HostProblem("Another check is running. Retry when it finishes.") }
        // A concurrent process launch can briefly share the open description
        // until exec closes it. Release the lock when our check finishes even
        // if that child still has a descriptor.
        defer { _ = flock(fd, LOCK_UN) }
        return try body()
    }

    func retainedProof(tree: ReviewTree) throws -> String? {
        guard let saved = try witness(), saved.successor != nil,
              let time = try confirmation(for: saved),
              try digest(tree.source("Plans/\(series)/" + saved.claim)) == saved.hash
        else { return nil }
        return try digest(reviewJSON([saved.hash, saved.request, saved.successor ?? "", time]))
    }

    func watch(_ request: ReviewRequest) throws {
        try save(Watch(series: series, request: request), as: "watch")
    }

    func stop() throws {
        try FileManager.default.removeItem(at: url("watch"))
    }

    func witness() throws -> ReviewWitness? {
        guard FileManager.default.fileExists(atPath: url("witness").path) else { return nil }
        return try JSONDecoder().decode(ReviewWitness.self, from: Data(contentsOf: url("witness")))
    }

    private func proofName(_ witness: ReviewWitness) throws -> String {
        guard let successor = witness.successor else { throw Access.invalid }
        return "landed-" + digest(Data((successor + witness.hash + witness.request).utf8))
    }

    func confirm(_ witness: ReviewWitness, at time: String) throws {
        try save(time, as: proofName(witness))
    }

    func confirmation(for witness: ReviewWitness) throws -> String? {
        let path = try url(proofName(witness))
        guard FileManager.default.fileExists(atPath: path.path) else { return nil }
        return try JSONDecoder().decode(String.self, from: Data(contentsOf: path))
    }

    func saveWitness(_ value: ReviewWitness?) throws {
        try save(value, as: "witness")
    }

    func save(
        _ result: CheckedReview,
        request: ReviewRequest,
        staged: String,
        claims: String,
        head: String,
        tree: ReviewTree,
    ) throws {
        try save(
            SavedReport(
                report: result.report,
                registration: result.registration,
                fingerprint: result.fingerprint,
                sources: request.sources,
                staged: staged,
                claims: claims,
                head: head,
                proof: retainedProof(tree: tree),
                observedDigest: observations().observationDigest(),
            ),
            as: "report",
        )
    }

    func invalidate(_ state: String) throws {
        try save(state, as: "report")
    }
}

enum ClearanceReports {
    static func reset(home: URL) throws {
        let directory = home.appending(path: "clearance")
        if FileManager.default.fileExists(atPath: directory.path) {
            try FileManager.default.removeItem(at: directory)
        }
    }

    static func digest(home: URL, series: String, registration: String) -> String? {
        let path = ClearanceFiles(home: home, series: series).url("report")
        guard let data = try? Data(contentsOf: path), let saved = try? JSONDecoder().decode(
            SavedReport.self,
            from: data,
        ), saved.registration == registration else { return nil }
        return MrReviewServiceCore.digest(data)
    }

    static func read(checkout: URL, home: URL, series: String) throws -> ReviewClearance {
        let files = ClearanceFiles(home: home, series: series)
        let data = try? Data(contentsOf: files.url("report"))
        let checking = data.flatMap { try? JSONDecoder().decode(
            String.self,
            from: $0,
        ) } == "checking"
        let saved = data.flatMap { try? JSONDecoder().decode(SavedReport.self, from: $0) }
        let tree = ReviewTree(checkout: checkout, series: series)
        let library = try PlanLibrary(root: checkout)
        return try library.withReviewScope(series: series) { current in
            let observed = try files.observations()
            let saved = saved?.registration == current.registration ? saved : nil
            let time = saved?.report.checkedAt.flatMap { ISO8601DateFormatter().date(from: $0) }
            if let saved, saved.registration == current.registration,
               saved.fingerprint == current.fingerprint,
               try saved.observedDigest == observed.observationDigest(),
               let time, (0 ... 300).contains(Date().timeIntervalSince(time)),
               !saved.report.publication.hasPrefix("Verified ") || saved.proof != nil,
               (try? files.retainedProof(tree: tree)) == saved.proof,
               (try? tree.indexFingerprint()) == saved.staged,
               (try? tree.reference("HEAD")) == saved.head,
               (try? tree.claimFingerprint()) == saved.claims,
               saved.sources
                   .allSatisfy({ path, hash in
                       (try? MrReviewServiceCore.digest(tree.source(path))) == hash })
            {
                // A dated private report can name an inaccessible or retired
                // repository in any evidence, disposition or failure message.
                return observed.isEmpty ? saved.report : saved.report.privateSummary
            }
            let open = current.discussion.threads.filter { !$0.resolved }
                .map { "Resolve thread " + $0.id }
            let reason = checking ? "Rechecking GitHub and local changes." : "Run clearance check on the designated Mac checkout. No current check covers these inputs."
            let status = ClearanceResult(
                status: open.isEmpty ? (checking ? "checking" : "unknown") : "blocked",
                blockers: open,
                unknowns: [reason],
            )
            return ReviewClearance(
                checkedAt: saved?.report.checkedAt,
                scope: saved?.report.scope ?? "series",
                signOff: status,
                completion: status,
                publication: "Publication unverified",
                evidence: [],
            )
        }
    }

    @concurrent static func monitor(checkout: URL, home: URL) async throws {
        let directory = home.appending(path: "clearance")
        while !Task.isCancelled {
            let paths = (try? FileManager.default.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: nil,
            )) ?? []
            for path in paths where path.pathExtension == "watch" {
                try Task.checkCancellation()
                guard let data = try? Data(contentsOf: path),
                      let watch = try? JSONDecoder().decode(Watch.self, from: data),
                      let command = try? ClearanceCommand(
                          checkout: checkout,
                          home: home,
                          series: watch.series,
                      ),
                      command.files.url("watch").standardizedFileURL == path.standardizedFileURL
                else { continue }
                try? command.files.exclusive {
                    guard try Data(contentsOf: path) == data else { return }
                    do {
                        guard try command.library.seriesIdentity(series: watch.series) == watch
                            .request.registration
                        else {
                            try command.files.stop()
                            return
                        }
                        try command.files.invalidate("checking")
                        _ = try command.check(watch.request, mode: "check")
                    } catch {
                        try? command.files.invalidate("unknown")
                    }
                }
            }
            do { try await Task.sleep(for: .seconds(120)) } catch { return }
        }
    }
}

extension ReviewClearance {
    fileprivate var privateSummary: ReviewClearance {
        let message = "Inspect linked reviews and the full clearance report on the mini."
        func summary(_ result: ClearanceResult) -> ClearanceResult {
            ClearanceResult(
                status: result.status,
                blockers: result.blockers.isEmpty ? [] : [message],
                unknowns: result.unknowns.isEmpty ? [] : [message],
            )
        }
        return ReviewClearance(
            checkedAt: checkedAt,
            scope: scope,
            signOff: summary(signOff),
            completion: summary(completion),
            publication: publication,
            evidence: [message],
        )
    }
}
