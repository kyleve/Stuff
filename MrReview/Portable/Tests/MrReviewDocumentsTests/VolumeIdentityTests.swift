#if os(macOS)
    import Darwin
    import Foundation
    @testable import MrReviewDocuments
    import Testing

    @Test func directoryIdentityUsesTheVolumeAndInodeOfTheOpenedDirectory() throws {
        try withCheckout { fixture in
            let directory = try FileTree(root: fixture.root)
            let volume = try #require(fixture.root.resourceValues(forKeys: [.volumeUUIDStringKey])
                .volumeUUIDString)
            let inode = try FileManager.default
                .attributesOfItem(atPath: fixture.root.path)[.systemFileNumber]
            let number = try #require(inode as? NSNumber)
            #expect(try directory.identity() == "\(volume):\(number)")
            #expect(try FileTree(root: fixture.series).identity() != directory.identity())
            #expect(throws: DocumentError.self) { try VolumeIdentity.read(from: -1) }
        }
    }

    @Test func onlyThePinnedVolumeCanKeepItsOriginalDirectoryHashes() throws {
        let original = VolumeIdentity(id: UUID())
        let replacement = VolumeIdentity(id: UUID())
        let pin = "\(original.id.uuidString):9876"
        #expect(try original.directory(inode: 42, legacy: pin) == "9876:42")
        #expect(try original.directory(inode: 43, legacy: pin) != "9876:42")
        #expect(try replacement
            .directory(inode: 42, legacy: pin) == "\(replacement.id.uuidString):42")
        for malformed in ["", "invalid:9876", "\(original.id):0", "\(pin):1"] {
            #expect(throws: DocumentError.self) {
                try original.directory(inode: 42, legacy: malformed)
            }
        }
    }
#endif
