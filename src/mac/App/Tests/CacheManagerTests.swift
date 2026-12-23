import Foundation
@testable import Riftglass
import Testing

struct CacheManagerTests {
    @Test func pruneKeepsRecentFilesAndTheNewestPatches() throws {
        let fileManager = FileManager.default
        let root = fileManager.temporaryDirectory.appending(path: "rg-\(UUID())", directoryHint: .isDirectory)
        defer { try? fileManager.removeItem(at: root) }
        let caches = root.appending(path: "caches"), patches = root.appending(path: "ddragon")
        let icons = caches.appending(path: "icons")
        try fileManager.createDirectory(at: icons, withIntermediateDirectories: true)
        for version in ["16.9.1", "16.24.1", "16.23.1", "16.10.1", "notes"] {
            try fileManager.createDirectory(at: patches.appending(path: version), withIntermediateDirectories: true)
        }
        let now = Date()
        for (name, age) in [("new.png", 0), ("old.png", CacheManager.cacheLifetime + 60)] {
            let file = icons.appending(path: name)
            try Data("x".utf8).write(to: file)
            try fileManager.setAttributes([.modificationDate: now - age], ofItemAtPath: file.path)
        }

        CacheManager.prune(caches: caches, patches: patches, now: now)

        #expect(try fileManager.contentsOfDirectory(atPath: icons.path) == ["new.png"])
        // Numeric order: 16.9.1 is older than 16.10.1. What is no patch is left alone.
        #expect(try Set(fileManager.contentsOfDirectory(atPath: patches.path)) == ["16.24.1", "16.23.1", "notes"])
    }
}
