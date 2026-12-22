import CArchive
import Foundation
#if canImport(Darwin)
    import Darwin
#else
    import Glibc
#endif

extension FileTree {
    func children() throws -> [String] {
        // Opening "." gives each enumeration its own offset, even during a retry.
        let fd = openat(descriptor, ".", O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard fd >= 0 else { throw DocumentError.invalid("Cannot inspect revision directory.") }
        guard let stream = fdopendir(fd) else {
            close(fd)
            throw DocumentError.invalid("Cannot enumerate revision directory.")
        }
        defer { closedir(stream) }
        var names: [String] = []
        var seen: Set<String> = []
        while true {
            errno = 0
            guard let item = mr_next_name(stream) else {
                guard errno == 0
                else { throw DocumentError.invalid("Incomplete directory listing.") }
                break
            }
            guard let name = String(validatingCString: item)
            else { throw DocumentError.invalid("Invalid UTF-8 filename.") }
            if name == "." || name == ".." {
                continue
            }
            guard Self.component(name), seen.insert(name).inserted, names.count < 16384 else {
                throw DocumentError.invalid("Unsafe, duplicate or excessive directory entries.")
            }
            names.append(name)
        }
        return names.sorted()
    }

    func createDirectory(_ name: String, exclusive: Bool) throws -> FileTree {
        guard Self.component(name) else { throw DocumentError.invalid("Invalid archive path.") }
        if mkdirat(descriptor, name, 0o700) != 0 {
            guard !exclusive,
                  errno == EEXIST else { throw DocumentError.invalid("Cannot create \(name).") }
        }
        return try directory(name)
    }

    func writeNew(_ path: String, bytes: Data) throws {
        var parts = try Self.components(path)
        let name = parts.removeLast()
        var parent = self
        for part in parts {
            parent = try parent.createDirectory(part, exclusive: false)
        }
        let fd = openat(
            parent.descriptor,
            name,
            O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC,
            0o600,
        )
        guard fd >= 0
        else { throw DocumentError.invalid("Cannot write new archive input \(path).") }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        try file.write(contentsOf: bytes)
        try file.synchronize()
        try file.close()
    }

    func lockSeries(wait: () -> Void = { Thread.sleep(forTimeInterval: 0.01) }) throws {
        // A background refresh can briefly own the same lock as a recorder.
        // Allow half a second for it to finish. Only retry acquisition, before
        // checking inputs or performing any part of the transaction.
        var remainingWaits = 50
        while mr_lock_directory(descriptor) != 0 {
            guard errno == EWOULDBLOCK, remainingWaits > 0 else {
                throw DocumentError.invalid("Series busy or unavailable. Retry the same request.")
            }
            remainingWaits -= 1
            wait()
        }
    }

    func install(_ name: String, into versions: FileTree, as entry: String) throws {
        guard Self.component(name), Self.component(entry),
              mr_install_directory(descriptor, name, versions.descriptor, entry) == 0
        else {
            throw DocumentError
                .invalid(
                    "Cannot install revision. Check collisions and ensure Git metadata and the series share a filesystem.",
                )
        }
    }

    func requireFiles(_ expected: Set<String>) throws {
        var remaining = expected
        func visit(_ directory: FileTree, prefix: String) throws {
            for name in try directory.children() {
                let path = prefix + name
                if remaining.remove(path) != nil {
                    guard try directory.isRegular(name)
                    else { throw DocumentError.invalid("Unsafe archive file: \(path)") }
                } else if expected.contains(where: { $0.hasPrefix(path + "/") }) {
                    try visit(directory.directory(name), prefix: path + "/")
                } else {
                    throw DocumentError.invalid("Unexpected archive entry: \(path)")
                }
            }
        }
        try visit(self, prefix: "")
        guard remaining.isEmpty
        else {
            throw DocumentError
                .invalid("Missing archive input: \(remaining.sorted().joined(separator: ", "))")
        }
    }
}
