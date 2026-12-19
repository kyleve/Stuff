import Darwin
import Foundation

/// A run owns one directory and a sibling lock. Use a separate open file description
/// for each writer so an orphaned helper can keep its directory alive after a crash.
struct WorldDirectory: Sendable {
    let url: URL
    private let run: Run

    /// Sample at a known point (e.g. before releasing a group of live worlds).
    /// st_blocks is the allocated size in 512-byte blocks, including side files.
    struct Footprint: Sendable, Equatable {
        let entries: Int
        let files: Int
        let allocatedBytes: Int64

        init(in directory: URL) throws {
            let paths = try FileManager.default.subpathsOfDirectory(atPath: directory.path)
            entries = paths.count
            var bytes: Int64 = 0
            var files = 0
            for path in paths {
                var info = stat()
                guard lstat(directory.appending(path: path).path, &info) == 0
                else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
                if info.st_mode & S_IFMT == S_IFREG {
                    files += 1
                }
                bytes += info.st_blocks * 512
            }
            self.files = files
            allocatedBytes = bytes
        }
    }

    enum Failure: Error {
        case unsafeEntry
        case writerStillActive
        case helperTimedOut
        case removal(any Error)
        case identity
        case cleanup(original: any Error, removal: any Error)
    }

    enum Milestone: Sendable {
        case marked
        case beforeRemoval
        case removed
    }

    static func run(
        parent: URL? = nil,
        isolation _: isolated (any Actor)? = #isolation,
        observe: (Milestone) throws -> Void = { _ in },
        _ body: (WorldDirectory) async throws -> Void,
    ) async throws {
        let home = parent ?? FileManager.default.temporaryDirectory.appending(path: "MrReviewTests")
        // Foundation reports the system temporary directory through /var, a symlink.
        // Expand only Apple's aliases so O_NOFOLLOW_ANY rejects links inside it.
        let path = home.path
        let real = path.hasPrefix("/var/") || path.hasPrefix("/tmp/")
            ? URL(filePath: "/private" + path) : home
        try Run.recover(in: real)
        let run = try Run.create(in: real)
        let original: (any Error)?
        do {
            try observe(.marked)
            let url = try run.createWorld()
            try await body(WorldDirectory(url: url, run: run))
            original = nil
        } catch {
            original = error
        }
        do {
            try await run.cleanUp(observe: observe)
        } catch {
            if let original {
                throw Failure.cleanup(original: original, removal: error)
            }
            throw Failure.removal(error)
        }
        if let original {
            throw original
        }
    }

    /// Git and OpenSSL in these tests need no input. Sending a read-only, locked
    /// descriptor at EOF makes ownership cross exec before the helper can write.
    func runHelper(
        _ process: Process,
        timeout: DispatchTimeInterval = .seconds(20),
        launched: () -> Void = {},
    ) throws {
        let stopped = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in stopped.signal() }
        let input = try run.writer()
        process.standardInput = input
        try Self.closing(input) {
            try process.run()
            launched()
            if stopped.wait(timeout: .now() + timeout) == .timedOut {
                // Only terminate the process we started. A writer ignoring SIGTERM
                // keeps its own lease, so cleanup fails without deleting live data.
                if process.isRunning {
                    process.terminate()
                }
                guard stopped.wait(timeout: .now() + .seconds(2)) == .success,
                      !process.isRunning else { throw Failure.writerStillActive }
                throw Failure.helperTimedOut
            }
            guard !process.isRunning else { throw Failure.writerStillActive }
        }
    }

    /// A test can keep its directory value for diagnostics. Close handles at
    /// the scope boundary even when another object retains that value.
    private static func closing(_ file: FileHandle, _ operation: () throws -> Void) throws {
        do {
            try operation()
        } catch {
            let original = error
            do { try file.close() }
            catch { throw Failure.cleanup(original: original, removal: error) }
            throw original
        }
        try file.close()
    }
}

extension WorldDirectory {
    fileprivate struct Run: Sendable {
        let root: URL
        let lock: FileHandle
        let stamp: String

        var marker: URL {
            root.appendingPathExtension("lock")
        }

        static func create(in parent: URL) throws -> Run {
            try withParentLock(parent) {
                let root = parent.appending(path: "run-" + UUID().uuidString)
                let marker = root.appendingPathExtension("lock")
                guard try metadata(root) == nil else { throw Failure.unsafeEntry }
                let file = try openFile(marker, O_CREAT | O_EXCL | O_RDWR)
                guard flock(file.fileDescriptor, LOCK_SH | LOCK_NB) == 0 else { throw errnoError() }
                let stamp = try identity(of: file, at: marker)
                try file.write(contentsOf: Data(stamp.utf8))
                return Run(root: root, lock: file, stamp: stamp)
            }
        }

        func createWorld() throws -> URL {
            guard mkdir(root.path, 0o700) == 0 else { throw Self.errnoError() }
            let directory = try Self.openFile(root, O_DIRECTORY | O_RDONLY)
            let identity = try Self.identity(of: directory, at: root)
            try lock.write(contentsOf: Data(identity.utf8))
            let world = root.appending(path: "world-" + UUID().uuidString)
            guard mkdir(world.path, 0o700) == 0 else { throw Self.errnoError() }
            return world
        }

        func writer() throws -> FileHandle {
            let input = try Self.openFile(marker, O_RDONLY)
            guard flock(input.fileDescriptor, LOCK_SH | LOCK_NB) == 0,
                  try Self.identity(of: input, at: marker) == stamp
            else { throw Failure.unsafeEntry }
            try input.seekToEnd()
            return input
        }

        func cleanUp(
            isolation _: isolated (any Actor)? = #isolation,
            observe: (Milestone) throws -> Void,
        ) async throws {
            // Process termination can be observed just before the last duplicate
            // descriptor is closed. Require the actual exclusive lock, even on
            // cancellation, and bound the wait if a writer really is still alive.
            let deadline = ContinuousClock.now.advanced(by: .seconds(2))
            while true {
                let attempt = Result { try claimForRemoval() }
                if case .success(false) = attempt, ContinuousClock.now < deadline {
                    await Task.yield()
                    continue
                }
                try WorldDirectory.closing(lock) {
                    guard try attempt.get() else { throw Failure.writerStillActive }
                    try remove(observe: observe)
                }
                return
            }
        }

        private func claimForRemoval() throws -> Bool {
            // A failed upgrade may drop the owner's shared lock. Restore it
            // before letting a sweeper inspect the marker between attempts.
            try Self.withParentLock(root.deletingLastPathComponent()) {
                if flock(lock.fileDescriptor, LOCK_EX | LOCK_NB) == 0 {
                    return true
                }
                guard errno == EWOULDBLOCK,
                      flock(lock.fileDescriptor, LOCK_SH | LOCK_NB) == 0
                else { throw Self.errnoError() }
                return false
            }
        }

        static func recover(in parent: URL) throws {
            let names = try withParentLock(parent) {
                try FileManager.default.contentsOfDirectory(atPath: parent.path)
            }
            var firstFailure: (any Error)?
            var seen = Set<UUID>()
            for name in names {
                do {
                    guard let id = UUID(uuidString: String(name.dropFirst(4).prefix(36))) else {
                        throw Failure.unsafeEntry
                    }
                    let run = "run-" + id.uuidString
                    guard name == run || name == run + ".lock" else { throw Failure.unsafeEntry }
                    guard seen.insert(id).inserted else { continue }
                    if let stale = try claim(parent: parent, run: run) {
                        try WorldDirectory.closing(stale.lock) {
                            try stale.remove(observe: { _ in })
                        }
                    }
                } catch {
                    // An unrelated entry must fail the check without blocking
                    // recovery of other, independently verified directories.
                    if firstFailure == nil {
                        firstFailure = error
                    }
                }
            }
            if let firstFailure {
                throw firstFailure
            }
        }

        private static func claim(parent: URL, run: String) throws -> Run? {
            let root = parent.appending(path: run)
            return try withParentLock(parent) {
                let marker = root.appendingPathExtension("lock")
                guard let entry = try metadata(marker) else {
                    // An active runner may have finished since the listing.
                    guard try metadata(root) == nil else { throw Failure.unsafeEntry }
                    return nil
                }
                guard entry.st_mode & S_IFMT == S_IFREG else { throw Failure.unsafeEntry }
                let file = try openFile(marker, O_RDONLY)
                guard flock(file.fileDescriptor, LOCK_EX | LOCK_NB) == 0 else {
                    if errno == EWOULDBLOCK {
                        return nil
                    }
                    throw errnoError()
                }
                let stamp = try identity(of: file, at: marker)
                return Run(root: root, lock: file, stamp: stamp)
            }
        }

        private func remove(observe: (Milestone) throws -> Void) throws {
            // A concurrent spawn can briefly duplicate an O_CLOEXEC descriptor.
            // Unlock the exclusive claim explicitly so an immediate retry after
            // a failed removal can see it. Helpers have their own shared locks.
            defer { flock(lock.fileDescriptor, LOCK_UN) }
            try observe(.beforeRemoval)
            guard try Self.identity(of: lock, at: marker) == stamp
            else { throw Failure.unsafeEntry }
            try lock.seek(toOffset: 0)
            let bytes = try lock.read(upToCount: 1024) ?? Data()
            guard bytes.starts(with: stamp.utf8) else { throw Failure.unsafeEntry }
            if try Self.metadata(root) != nil {
                let directory = try Self.openFile(root, O_RDONLY | O_DIRECTORY)
                let saved = try Self.identity(of: directory, at: root)
                guard bytes == Data((stamp + saved).utf8) else { throw Failure.unsafeEntry }
                try FileManager.default.removeItem(at: root)
            }
            try observe(.removed)
            // A sweeper may be opening a listed marker. Serialize unlink with
            // that open, but not with the recursive deletion above.
            try Self.withParentLock(root.deletingLastPathComponent()) {
                guard try Self.metadata(root) == nil,
                      try Self.identity(of: lock, at: marker) == stamp
                else { throw Failure.unsafeEntry }
                guard unlink(marker.path) == 0 else { throw Self.errnoError() }
            }
        }

        /// Serialize ownership transitions only. Never hold the parent lock over
        /// an await, process launch or recursive deletion.
        private static func withParentLock<Value>(
            _ parent: URL,
            _ body: () throws -> Value,
        ) throws -> Value {
            if try metadata(parent) == nil {
                let ancestor = try openFile(
                    parent.deletingLastPathComponent(),
                    O_DIRECTORY | O_RDONLY,
                )
                if mkdirat(ancestor.fileDescriptor, parent.lastPathComponent, 0o700) != 0,
                   errno != EEXIST
                {
                    throw errnoError()
                }
            }
            let directory = try openFile(parent, O_DIRECTORY | O_RDONLY)
            defer { withExtendedLifetime(directory) {} }
            guard flock(directory.fileDescriptor, LOCK_EX) == 0 else { throw errnoError() }
            _ = try identity(of: directory, at: parent)
            return try body()
        }

        private static func metadata(_ url: URL) throws -> stat? {
            var value = stat()
            if lstat(url.path, &value) == 0 {
                return value
            }
            if errno == ENOENT {
                return nil
            }
            throw errnoError()
        }

        private static func identity(of file: FileHandle, at url: URL) throws -> String {
            var info = stat()
            guard fstat(file.fileDescriptor, &info) == 0,
                  let entry = try metadata(url),
                  entry.st_dev == info.st_dev, entry.st_ino == info.st_ino,
                  info.st_uid == getuid(), info.st_mode & 0o077 == 0,
                  info.st_mode & S_IFMT == S_IFDIR ||
                  (info.st_mode & S_IFMT == S_IFREG && info.st_nlink == 1)
            else { throw Failure.unsafeEntry }
            let birth = info.st_birthtimespec
            return "\(url.lastPathComponent) \(info.st_dev) \(info.st_ino) \(birth.tv_sec) \(birth.tv_nsec)\n"
        }

        private static func openFile(_ url: URL, _ flags: Int32) throws -> FileHandle {
            let fd = open(url.path, flags | O_CLOEXEC | O_NOFOLLOW_ANY | O_NONBLOCK, 0o600)
            guard fd >= 0 else { throw errnoError() }
            return FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        }

        private static func errnoError() -> POSIXError {
            POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }
}
