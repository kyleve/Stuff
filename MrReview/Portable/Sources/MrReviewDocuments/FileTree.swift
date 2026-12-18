import Foundation
#if canImport(Darwin)
    import Darwin
#else
    import Glibc
#endif

/// Every hop is relative to a directory we have already opened. A concurrent symlink
/// replacement therefore fails or leaves us reading the original directory.
final class FileTree: Sendable {
    #if canImport(Darwin)
        private static let typeMask = mode_t(Darwin.S_IFMT)
        private static let folderMode = mode_t(Darwin.S_IFDIR)
        private static let fileMode = mode_t(Darwin.S_IFREG)
    #else
        private static let typeMask = mode_t(Glibc.S_IFMT)
        private static let folderMode = mode_t(Glibc.S_IFDIR)
        private static let fileMode = mode_t(Glibc.S_IFREG)
    #endif

    let descriptor: Int32

    init(root: URL) throws {
        guard root.isFileURL else { throw DocumentError.invalid("Choose a local checkout.") }
        descriptor = open(root.path, Self.directoryFlags)
        guard descriptor >= 0
        else { throw DocumentError.invalid("Cannot open checkout directory.") }
    }

    private init(opened: Int32) {
        descriptor = opened
    }

    deinit { close(descriptor) }

    private static var directoryFlags: Int32 {
        O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW
    }

    static func component(_ name: String) -> Bool {
        !name.isEmpty && name != "." && name != ".." && !name.contains("/") &&
            !name.contains("\\") && !name.unicodeScalars
            .contains(where: CharacterSet.controlCharacters.contains)
    }

    static func components(_ path: String) throws -> [String] {
        let names = path.components(separatedBy: "/")
        guard names.count <= 32, names.allSatisfy(component) else {
            throw DocumentError.invalid("Invalid relative path.")
        }
        return names
    }

    func directory(_ path: String) throws -> FileTree {
        var parent = self
        for name in try Self.components(path) {
            let next = openat(parent.descriptor, name, Self.directoryFlags)
            guard next >= 0
            else { throw DocumentError.invalid("Unavailable or unsafe directory: \(name)") }
            parent = FileTree(opened: next)
        }
        return parent
    }

    func identity() throws -> String {
        var info = stat()
        guard fstat(descriptor, &info) == 0
        else { throw DocumentError.invalid("Cannot identify directory.") }
        #if os(macOS)
            // macOS can assign the same volume a different device number after reboot.
            // Read the UUID from the open directory so replacing its path cannot redirect us.
            let volume = try VolumeIdentity.read(from: descriptor)
            return try volume.directory(inode: info.st_ino)
        #else
            return "\(info.st_dev):\(info.st_ino)"
        #endif
    }

    /// Git lists deleted tracked paths until the deletion is staged. A deleted page
    /// drops out of the live map, while a symlink replacement must remain an error.
    func exists(_ name: String, directory: Bool) throws -> Bool {
        guard Self.component(name) else { throw DocumentError.invalid("Invalid child name.") }
        var info = stat()
        if fstatat(descriptor, name, &info, AT_SYMLINK_NOFOLLOW) == 0 {
            return !directory || (info.st_mode & Self.typeMask) == Self.folderMode
        }
        guard errno == ENOENT
        else { throw DocumentError.invalid("Cannot inspect directory entry.") }
        return false
    }

    func isRegular(_ path: String) throws -> Bool {
        var names = try Self.components(path)
        let name = names.removeLast()
        let parent = try names.isEmpty ? self : directory(names.joined(separator: "/"))
        var info = stat()
        return fstatat(parent.descriptor, name, &info, AT_SYMLINK_NOFOLLOW) == 0 &&
            (info.st_mode & Self.typeMask) == Self.fileMode && info.st_nlink == 1
    }

    func read(_ path: String, limit: Int) throws -> Data {
        var names = try Self.components(path)
        let name = names.removeLast()
        let parent = try names.isEmpty ? self : directory(names.joined(separator: "/"))
        // Check before open as well, so a preexisting device or FIFO is never opened.
        guard try parent.isRegular(name)
        else { throw DocumentError.invalid("Missing or unsafe file: \(path)") }
        let fd = openat(parent.descriptor, name, O_RDONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw DocumentError.invalid("Cannot open \(path)") }
        let file = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        var info = stat()
        guard fstat(fd, &info) == 0, (info.st_mode & Self.typeMask) == Self.fileMode,
              info.st_nlink == 1, info.st_size <= limit
        else {
            throw DocumentError.invalid("Unsafe or oversized file: \(path)")
        }
        var data = Data()
        while let part = try file.read(upToCount: min(65536, limit - data.count + 1)),
              !part.isEmpty
        {
            data.append(part)
            guard data.count <= limit
            else { throw DocumentError.invalid("File exceeds limit: \(path)") }
        }
        guard data.count == info.st_size
        else { throw DocumentError.invalid("File changed during read: \(path)") }
        return data
    }
}
