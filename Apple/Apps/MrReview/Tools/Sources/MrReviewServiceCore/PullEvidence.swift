import Darwin
import Foundation
import MrReviewAPI

/// The local socket accepts only a UUID from the checker's private output directory.
/// All Git inputs are verified again at the explicitly selected side of a saved comparison.
struct PullEvidenceCommand: Codable, Sendable {
    let target: PullDestination
    let side: PullSide
    let run: UUID

    init(_ args: [String]) throws {
        guard args.count == 7, args[1] == "import", let url = URL(string: args[2]),
              let target = PullDestination(url: url), args[3] == "--side",
              let side = PullSide(rawValue: args[4]), args[5] == "--run",
              let run = UUID(uuidString: args[6]) else { throw Access.invalid }
        self.target = target
        self.side = side
        self.run = run
    }
}

enum ProtocolReceipts {
    static let limit = 224 * 1024

    static func read(_ id: UUID) throws -> Data {
        let folder = URL.applicationSupportDirectory.appending(path: "Mr Review Evidence")
        var info = stat()
        guard lstat(folder.path, &info) == 0, info.st_mode & S_IFMT == S_IFDIR,
              info.st_uid == getuid(), info.st_mode & 0o077 == 0
        else {
            throw HostProblem(
                "No private checker captures available. Run ./tla-check --review-at first.",
            )
        }
        let fd = open(folder.path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw Access.missing }
        defer { close(fd) }
        guard fstat(fd, &info) == 0, info.st_uid == getuid(),
              info.st_mode & 0o077 == 0 else { throw Access.invalid }
        let file = openat(
            fd,
            id.uuidString.lowercased() + ".json",
            O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK,
        )
        guard file >= 0 else { throw HostProblem("Could not open this checker capture.") }
        let handle = FileHandle(fileDescriptor: file, closeOnDealloc: true)
        guard fstat(file, &info) == 0, info.st_mode & S_IFMT == S_IFREG, info.st_uid == getuid(),
              info.st_nlink == 1, info.st_mode & 0o077 == 0,
              info.st_size <= limit else { throw Access.invalid }
        return try CheckoutCommand.boundedRead(handle, limit: limit)
    }
}

extension PullFiles {
    private func evidenceURL(comparison: String, folder: String, revision: String) -> URL {
        let key = digest(Data([comparison, folder, revision].joined(separator: "\0").utf8))
        return directory.deletingLastPathComponent().appending(path: "protocol-evidence")
            .appending(path: key)
    }

    func protocolEvidence(
        comparison: String,
        folder: String,
        revision: String,
    ) throws -> ProtocolEvidence? {
        let url = evidenceURL(comparison: comparison, folder: folder, revision: revision)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let record = try JSONDecoder().decode(ProtocolEvidence.self, from: Data(contentsOf: url))
        guard record.version == 1, record.revision == revision,
              record.folder == folder else { throw Access.stale }
        return record
    }

    func importEvidence(_ bytes: Data, target: PullDestination, side: PullSide) throws -> Data {
        let pin = try read(target.comparison, id: target.id)
        let commit = side == .old ? pin.diff.mergeBase : pin.diff.head
        let evidence = try JSONDecoder().decode(ProtocolEvidence.self, from: bytes)
        let fileName = /^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$/
        let folderParts = evidence.folder.split(separator: "/", omittingEmptySubsequences: false)
        guard bytes.count <= ProtocolReceipts.limit, evidence.version == 1,
              commit == evidence.revision,
              !folderParts.isEmpty, evidence.folder.utf8.count <= 512,
              folderParts.allSatisfy({ String($0).wholeMatch(of: fileName) != nil }),
              pin.diff.files
                  .contains(where: { $0[side]?.path.hasPrefix(evidence.folder + "/") == true }),
              evidence.inputs.count <= 128, evidence.inputs["manifest.json"] != nil,
              evidence.inputs[evidence.module] != nil, evidence.cases.count <= 65,
              evidence.module.hasSuffix(".tla"), PullGit.isHex(evidence.generatedSHA256, length: 64)
        else {
            throw HostProblem(
                "This capture does not match the selected revision and changed model folder.",
            )
        }
        let listing = try git.git(["ls-tree", "-z", commit + ":" + evidence.folder])
        var names = Set<String>()
        for item in listing.split(separator: 0) {
            guard let tab = item.firstIndex(of: 9),
                  let name = String(
                      data: item.suffix(from: item.index(after: tab)),
                      encoding: .utf8,
                  )
            else { throw Access.invalid }
            if name.hasSuffix(".tla") || name.hasSuffix(".cfg") || name == "manifest.json" {
                names.insert(name)
            }
        }
        guard names == Set(evidence.inputs.keys) else {
            throw HostProblem("The recording does not cover the complete set of model inputs.")
        }
        for (name, hash) in evidence.inputs {
            guard name.wholeMatch(of: fileName) != nil,
                  name == "manifest.json" || name.hasSuffix(".cfg") || name.hasSuffix(".tla"),
                  PullGit.isHex(hash, length: 64),
                  try digest(git.blob(commit: commit, path: evidence.folder + "/" + name)) == hash
            else { throw HostProblem("A recorded model input differs from the selected revision.") }
        }
        for run in evidence.cases {
            guard evidence.inputs[run.config] != nil, PullGit.isHex(run.logSHA256, length: 64),
                  ["boundedPass", "violation", "witness", "inconclusive"].contains(run.outcome),
                  run.steps.count <= 128, run.outcome != "boundedPass" || run.steps.isEmpty,
                  run.steps.enumerated().allSatisfy({ offset, step in
                      step
                          .number == offset + 1 &&
                          (step.loopTo.map { (1 ... step.number).contains($0) } ?? true)
                  })
            else {
                throw HostProblem(
                    "The capture contains unsupported or inconsistent run evidence.",
                )
            }
        }
        let url = evidenceURL(
            comparison: target.comparison,
            folder: evidence.folder,
            revision: commit,
        )
        try Installation.secureDirectory(url.deletingLastPathComponent())
        try bytes.write(to: url, options: .atomic)
        return Data(digest(bytes).utf8)
    }
}

extension Library {
    func importProtocolEvidence(_ command: PullEvidenceCommand) async throws -> Data {
        let target = command.target
        let source = try pullSource(id: target.id, token: nil)
        guard source.registration == target.registration else { throw Access.stale }
        let receipt = try await checkedPull(target.id, source, nil) { files in
            let bytes = try ProtocolReceipts.read(command.run)
            return try files.importEvidence(bytes, target: target, side: command.side)
        }
        // A saved comparison keeps its identity when new run evidence arrives.
        // The rules version wakes both devices to refresh its presentation.
        var next = state
        next.ruleVersion = UUID()
        try store.save(next)
        notify(changed: true, resource: .rules)
        return receipt
    }
}
