import Foundation
import MrReviewAPI

extension PullGit {
    func image(diff: PullDiff, fileID: String, side: PullSide) throws -> Data {
        guard let file = diff.files.first(where: { $0.id == fileID }),
              let blob = file[side], let type = blob.imageType else { throw Access.invalid }
        let stored = try bytes(blob.oid, limit: Self.maxImageBytes)
        let contents: Data
        if stored.starts(with: "version https://git-lfs.github.com/".utf8) {
            let pointer = try SnapshotPointer(stored)
            let media = try transfer.image(root: root, repository: repository, pointer: stored)
            guard media.count == pointer.count, digest(media) == pointer.oid else {
                throw HostProblem(
                    "The downloaded image does not match its LFS pointer. Retry or inspect it in Git.",
                )
            }
            contents = media
        } else {
            contents = stored
        }
        do {
            try Raster.validate(contents, mediaType: type)
        } catch {
            throw HostProblem(
                "The image is unavailable, damaged, too large or in an unsupported format.",
            )
        }
        return contents
    }
}

private struct SnapshotPointer {
    let oid: String
    let count: Int

    init(_ bytes: Data) throws {
        let problem = HostProblem("This snapshot has an invalid or unsupported LFS pointer.")
        guard bytes.count <= 1024,
              let text = String(data: bytes, encoding: .ascii) else { throw problem }
        let fields = text.split(separator: "\n")
        guard fields.count == 3,
              let count = Int(fields[2].dropFirst("size ".count)), count > 0 else { throw problem }
        let oid = String(fields[1].dropFirst("oid sha256:".count))
        guard PullGit.isHex(oid, length: 64),
              text == "version https://git-lfs.github.com/spec/v1\noid sha256:\(oid)\nsize \(count)\n"
        else { throw problem }
        guard count <= PullGit.maxImageBytes else {
            throw HostProblem("This snapshot exceeds the image download limit.")
        }
        self.oid = oid
        self.count = count
    }
}
