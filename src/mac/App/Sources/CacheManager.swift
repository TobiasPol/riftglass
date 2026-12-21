import Foundation

/// Inspects and clears Riftglass's on-disk caches (OP.GG responses, Data Dragon JSONs, CommunityDragon augments,
/// icons).
enum CacheManager {
    static var directories: [URL] {
        [
            URL.cachesDirectory.appending(path: "Riftglass", directoryHint: .isDirectory),
            URL.applicationSupportDirectory.appending(path: "Riftglass", directoryHint: .isDirectory)
        ]
    }

    static func totalBytes() -> Int64 {
        directories.reduce(0) { $0 + directoryBytes($1) }
    }

    static func formattedSize(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    static func clearAll() {
        let fileManager = FileManager.default
        for directory in directories {
            guard let children = try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
            else { continue }
            for child in children {
                try? fileManager.removeItem(at: child)
            }
        }
    }

    /// Answers and icons older than this are deleted; what is still needed is downloaded again.
    static let cacheLifetime: TimeInterval = 60 * 24 * 3600
    /// Data Dragon patches kept: the current one and its predecessor.
    static let keptPatches = 2

    /// Removes what nothing reads any more. Every patch brings a new Data Dragon folder and new file
    /// names, so without this both directories only ever grow.
    static func prune(
        caches: URL = URL.cachesDirectory.appending(path: "Riftglass", directoryHint: .isDirectory),
        patches: URL = URL.applicationSupportDirectory.appending(
            path: "Riftglass/ddragon",
            directoryHint: .isDirectory
        ),
        now: Date = Date()
    ) {
        let fileManager = FileManager.default
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .contentModificationDateKey]
        let files = fileManager.enumerator(at: caches, includingPropertiesForKeys: Array(keys))
        while let file = files?.nextObject() as? URL {
            guard let values = try? file.resourceValues(forKeys: keys), values.isRegularFile == true,
                  let modified = values.contentModificationDate,
                  now.timeIntervalSince(modified) > cacheLifetime
            else { continue }
            try? fileManager.removeItem(at: file)
        }
        let versions = ((try? fileManager.contentsOfDirectory(atPath: patches.path)) ?? [])
            .filter { $0.first?.isNumber == true }
            .sorted { $0.compare($1, options: .numeric) == .orderedDescending }
        for version in versions.dropFirst(keptPatches) {
            try? fileManager.removeItem(at: patches.appending(path: version))
        }
    }

    private static func directoryBytes(_ directory: URL) -> Int64 {
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
        guard let enumerator = FileManager.default.enumerator(at: directory, includingPropertiesForKeys: keys)
        else { return 0 }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let values = try? fileURL.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true,
                  let size = values.fileSize
            else { continue }
            total += Int64(size)
        }
        return total
    }
}
