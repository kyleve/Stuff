#if os(macOS)
    import Darwin
    import Foundation

    struct VolumeIdentity {
        let id: UUID

        private static let legacy = ProcessInfo.processInfo.environment["MR_REVIEW_LEGACY_VOLUME"]

        static func read(from descriptor: Int32) throws -> Self {
            var attributes = attrlist()
            attributes.bitmapcount = UInt16(ATTR_BIT_MAP_COUNT)
            attributes.volattr = ATTR_VOL_INFO | UInt32(ATTR_VOL_UUID)
            // getattrlist returns a byte count followed by the requested 16-byte UUID.
            var buffer = (UInt32(0), uuid_t(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0))
            let size = MemoryLayout.size(ofValue: buffer)
            guard fgetattrlist(descriptor, &attributes, &buffer, size, 0) == 0,
                  buffer.0 == size,
                  withUnsafeBytes(of: buffer.1, { $0.contains { $0 != 0 } })
            else { throw DocumentError.invalid("Cannot identify the checkout volume.") }
            return Self(id: UUID(uuid: buffer.1))
        }

        /// The old device number is part of existing checkout, series and transaction hashes.
        /// Only the volume explicitly identified by the operator can inherit that namespace.
        func directory(inode: ino_t, legacy: String? = Self.legacy) throws -> String {
            if let legacy {
                let parts = legacy.split(separator: ":", omittingEmptySubsequences: false)
                guard parts.count == 2, let volume = UUID(uuidString: String(parts[0])),
                      volume.uuidString == parts[0],
                      volume.uuidString != "00000000-0000-0000-0000-000000000000",
                      let device = Int32(parts[1]), device > 0, String(device) == parts[1]
                else { throw DocumentError.invalid("Invalid legacy volume identity.") }
                if volume == id {
                    return "\(device):\(inode)"
                }
            }
            return "\(id.uuidString):\(inode)"
        }
    }
#endif
