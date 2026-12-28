import Darwin
import Foundation
import MrReviewAPI

/// Serve can keep forwarding secrets while the service is down. Every ancestor
/// must therefore stay under the operator's or the system's control. The HTTP
/// socket has a separate directory and lifetime from the local command socket.
final class ServeSocket: Sendable {
    let server: ReviewServer
    let path: String
    private let directoryFD: Int32
    private let receipt: URL

    private static let unsafePath = HostProblem(
        "Use a dedicated, existing owner-only directory outside the checkout for --socket. Use an absolute path of at most 103 bytes without symlinks or shared writable parents.",
    )
    private static let occupied = HostProblem(
        "The Serve socket is busy or belongs to another process. Choose a separate private directory.",
    )

    init(host: String, path: String, installation: Installation) throws {
        guard let server = try? ReviewServer(address: host),
              server.fingerprint == nil, server.address == host
        else {
            throw HostProblem("Use the exact lowercase node.tailnet.ts.net name for --tailscale.")
        }
        self.server = server
        self.path = path
        let pieces = path.split(separator: "/", omittingEmptySubsequences: false)
        guard pieces.count >= 3, pieces.first == "", path.utf8.count <= 103,
              pieces.dropFirst().allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." })
        else { throw Self.unsafePath }
        var parent = ""
        var info = stat()
        for component in pieces.dropFirst().dropLast() {
            parent += "/" + component
            guard lstat(parent, &info) == 0, info.st_mode & S_IFMT == S_IFDIR,
                  info.st_uid == getuid() || info.st_uid == 0,
                  Self.hasProtectedMode(info, at: parent),
                  Self.hasNoAllowACL(parent)
            else { throw Self.unsafePath }
        }
        var relation = FileManager.URLRelationship.other
        try FileManager.default.getRelationship(
            &relation,
            ofDirectoryAt: installation.checkout,
            toItemAt: URL(filePath: parent),
        )
        guard relation == .other, info.st_uid == getuid(), info.st_mode & 0o077 == 0
        else { throw Self.unsafePath }

        // Hummingbird removes an existing socket before binding. Serialize all
        // registrations targeting this directory and only allow cleanup of
        // the exact socket this registration recorded before a previous crash.
        let fd = open(parent, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw Self.unsafePath }
        do {
            guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { throw Self.occupied }
            receipt = installation.home.appending(path: "serve-\(digest(Data(path.utf8)))")
            if lstat(path, &info) == 0 {
                guard let previous = try? Data(contentsOf: receipt),
                      try Self.identity(info) == previous else { throw Self.occupied }
            } else if errno != ENOENT {
                throw Self.unsafePath
            }
        } catch {
            close(fd)
            throw error
        }
        directoryFD = fd
    }

    deinit { close(directoryFD) }

    func recordBoundSocket() throws {
        var info = stat()
        guard lstat(path, &info) == 0 else { throw Self.unsafePath }
        try Self.identity(info).write(to: receipt, options: .atomic)
    }

    private static func identity(_ info: stat) throws -> Data {
        guard info.st_mode & S_IFMT == S_IFSOCK, info.st_uid == getuid(),
              info.st_mode & 0o077 == 0 else { throw occupied }
        let birth = info.st_birthtimespec
        return Data("\(info.st_dev):\(info.st_ino):\(birth.tv_sec):\(birth.tv_nsec)".utf8)
    }

    private static func hasProtectedMode(_ info: stat, at path: String) -> Bool {
        guard info.st_mode & 0o002 == 0 else { return false }
        if info.st_mode & 0o020 == 0 {
            return true
        }
        // macOS allows its daemon group (gid 1) to write to this runtime directory.
        return path == "/private/var/run" && info.st_uid == 0 && info.st_gid == 1
    }

    /// A macOS ACL can grant access beyond the POSIX mode. Standard home
    /// directories often have a deny-delete entry, which is safe to retain.
    private static func hasNoAllowACL(_ path: String) -> Bool {
        guard let acl = acl_get_file(path, ACL_TYPE_EXTENDED) else { return errno == ENOENT }
        defer { acl_free(UnsafeMutableRawPointer(acl)) }
        var entry: acl_entry_t?
        var index = Int32(ACL_FIRST_ENTRY.rawValue)
        while acl_get_entry(acl, index, &entry) == 0 {
            var tag = ACL_UNDEFINED_TAG
            guard acl_get_tag_type(entry, &tag) == 0, tag == ACL_EXTENDED_DENY else { return false }
            index = Int32(ACL_NEXT_ENTRY.rawValue)
        }
        return true
    }
}
