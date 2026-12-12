import Darwin
import Foundation
import MrReviewDocuments

struct Options {
    private var values: [String: String] = [:]

    init(_ arguments: ArraySlice<String>, allowed: Set<String>) throws {
        var args = arguments
        while let key = args.popFirst() {
            guard allowed.contains(key), values[key] == nil, let value = args.popFirst(),
                  !value.isEmpty
            else { throw Access.invalid }
            values[key] = value
        }
    }

    subscript(_ key: String) -> String? {
        values[key]
    }

    func require(_ key: String) throws -> String {
        guard let value = values[key]
        else { throw HostProblem("Missing \(key). See ./mr-review --help.") }
        return value
    }
}

/// None of these operations needs a service registration or the private
/// process lock. PlanLibrary owns the cross-process series lock around record.
enum CheckoutCommand {
    static func run(_ args: [String], checkout: URL) throws -> Data {
        guard args.count >= 2 else { throw Access.invalid }
        let parts = args[1].components(separatedBy: "/")
        guard parts.count >= 2, parts[0] == "Plans", !parts.contains(""),
              args[0] == "source" ? parts.count >= 3 : parts.count == 2
        else { throw Access.invalid }
        let series = parts[1]
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        do {
            let documents = try PlanLibrary(root: checkout)
            switch args[0] {
                case "source":
                    let options = try Options(args.dropFirst(2), allowed: ["--revision"])
                    let path = try documents.archivedPath(
                        series: series,
                        revision: options.require("--revision"),
                        path: parts.dropFirst(2).joined(separator: "/"),
                    )
                    return Data("Plans/\(series)/\(path)".utf8)
                case "history" where args.count == 2:
                    return try encoder.encode(documents.history(series: series))
                case "check" where args.count == 2:
                    return try encoder.encode(documents.check(series: series))
                case "prepare":
                    var flags = Array(args.dropFirst(2))
                    let reconcile = flags.last == "--reconcile"
                    if reconcile {
                        flags.removeLast()
                    }
                    let options = try Options(flags[...], allowed: ["--out"])
                    let file = try RequestFile(path: options.require("--out"), checkout: checkout)
                    let request = try documents.prepare(series: series, reconciling: reconcile)
                    let data = try encoder.encode(request)
                    guard data.count <= RequestFile.limit else {
                        throw HostProblem(
                            "The private comparison exceeds 64 MiB. Reduce the input set and prepare again.",
                        )
                    }
                    try Comparison.show(
                        request,
                        documents: documents,
                        series: series,
                        directory: file.directory,
                    )
                    try file.save(data)
                    return data
                case "record":
                    let options = try Options(
                        args.dropFirst(2),
                        allowed: ["--request", "--name", "--author", "--order", "--base"],
                    )
                    let file = try RequestFile(
                        path: options.require("--request"),
                        checkout: checkout,
                    )
                    let request = try JSONDecoder().decode(PreparedRevision.self, from: file.load())
                    let name = try options.require("--name")
                    let author = try options.require("--author")
                    guard let explanation = try String(
                        data: boundedRead(.standardInput, limit: 2 * 1024 * 1024),
                        encoding: .utf8,
                    ) else {
                        throw HostProblem("Supply the UTF-8 explanation on standard input.")
                    }
                    let revision = try documents.record(
                        series: series,
                        request: request,
                        title: name,
                        author: author,
                        explanation: explanation,
                        order: options["--order"]?.components(separatedBy: ",") ?? [],
                        base: options["--base"],
                    )
                    // The acknowledgement is authoritative even if a later edit,
                    // merge or damaged neighbor makes the current state unreadable.
                    let current = try? documents.read(series: series).content.digest
                    let history = try? documents.check(series: series)
                    if current != revision.digest || history?.last?.id != revision.id {
                        FileHandle.standardError
                            .write(
                                Data(
                                    "Recorded. The draft or history has since changed or is unavailable. Review it separately.\n"
                                        .utf8,
                                ),
                            )
                    }
                    return try encoder.encode(revision)
                default: throw Access.invalid
            }
        } catch let error as DocumentError {
            throw HostProblem(printable(error.localizedDescription))
        } catch is DecodingError {
            throw HostProblem(
                "Invalid private request. Recover the original or prepare and review a new comparison.",
            )
        }
    }

    static func printable(_ text: String) -> String {
        let controls = CharacterSet.controlCharacters.subtracting(.init(charactersIn: "\n\t"))
        var safe = ""
        safe.reserveCapacity(text.utf8.count)
        for scalar in text.unicodeScalars {
            safe.unicodeScalars.append(controls.contains(scalar) ? "�" : scalar)
        }
        return safe
    }

    static func boundedRead(_ handle: FileHandle, limit: Int) throws -> Data {
        var data = Data()
        while let chunk = try handle.read(upToCount: 65536), !chunk.isEmpty {
            guard data.count + chunk.count <= limit else {
                throw HostProblem("Input exceeds the \(limit / (1024 * 1024)) MiB limit.")
            }
            data.append(chunk)
        }
        return data
    }
}

private struct RequestFile {
    /// A reconciliation can include one comparison per parent. Use the archive
    /// metadata budget and check it during preparation as well as replay.
    static let limit = 64 * 1024 * 1024

    let directory: URL
    private let file: URL

    init(path: String, checkout: URL) throws {
        let failure =
            HostProblem(
                "Use an absolute request file inside a private directory outside the checkout. Create one with mktemp -d.",
            )
        guard path.hasPrefix("/") else { throw failure }
        let destination = URL(filePath: path)
        directory = destination.deletingLastPathComponent().resolvingSymlinksInPath()
        file = directory.appending(path: destination.lastPathComponent)
        var root = stat()
        var parent = stat()
        guard stat(checkout.path, &root) == 0, stat(directory.path, &parent) == 0,
              parent.st_uid == getuid(), parent.st_mode & 0o077 == 0 else { throw failure }
        // Compare physical directory identities even for case-folding filesystems.
        var ancestor = directory
        while true {
            guard stat(ancestor.path, &parent) == 0,
                  parent.st_dev != root.st_dev || parent.st_ino != root.st_ino
            else { throw failure }
            if ancestor.path == "/" {
                break
            }
            ancestor.deleteLastPathComponent()
        }
    }

    func save(_ data: Data) throws {
        do { try data.write(to: file, options: .withoutOverwriting) }
        catch {
            throw HostProblem(
                "Cannot save the private request. Preserve earlier requests and choose a fresh path.",
            )
        }
    }

    func load() throws -> Data {
        let fd = open(file.path, O_RDONLY | O_NONBLOCK | O_CLOEXEC | O_NOFOLLOW)
        guard fd >= 0 else { throw HostProblem("Cannot open the original private request file.") }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_uid == getuid(), info.st_mode & S_IFMT == S_IFREG,
              info.st_nlink == 1, info.st_mode & 0o077 == 0
        else {
            throw HostProblem("The request must be a private regular file.")
        }
        return try CheckoutCommand.boundedRead(handle, limit: Self.limit)
    }
}
