import Foundation
import os

/// Rarity of an Arena / ARAM: Mayhem augment. One selection screen offers a single rarity.
public enum AugmentRarity: String, CaseIterable, Codable, Sendable {
    case silver
    case gold
    case prismatic

    /// CommunityDragon's `kSilver` / `kGold` / `kPrismatic`; event choices (`kEventChoice`) are none.
    init?(communityDragon raw: String) {
        switch raw {
        case "kSilver": self = .silver
        case "kGold": self = .gold
        case "kPrismatic": self = .prismatic
        default: return nil
        }
    }
}

/// Riot's own category of an augment, as far as a build tells them apart.
public enum AugmentTrait: String, Codable, Sendable {
    case damage = "kDamage"
    case resilience = "kResilience"
}

/// Static augment data: localized name, rarity, icon and category.
public struct AugmentInfo: Equatable, Sendable {
    public let id: Int
    public let name: String
    public let rarity: AugmentRarity
    public let iconURL: URL?
    public let traits: Set<AugmentTrait>

    public init(id: Int, name: String, rarity: AugmentRarity, iconURL: URL?, traits: Set<AugmentTrait> = []) {
        self.id = id
        self.name = name
        self.rarity = rarity
        self.iconURL = iconURL
        self.traits = traits
    }
}

/// Augment metadata from CommunityDragon's `cherry-augments.json` (Arena and ARAM: Mayhem share it;
/// IDs match OP.GG's `lol_list_aram_augments`). Riot's Data Dragon has no augment data.
///
/// CommunityDragon only serves `latest`, so the file is cached for a day and the stale copy is used
/// when offline. The in-memory copy follows the same rule (a stale one is retried after a few minutes),
/// so a patch day mid-session still brings new augments.
public actor AugmentCatalog {
    public static let baseURL =
        URL(string: "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/global/")!
    static let timeToLive: TimeInterval = 24 * 3600
    /// Retry interval after falling back to a stale copy.
    static let retryInterval: TimeInterval = 10 * 60

    private let fetcher: any HTTPFetching
    private let cacheFile: URL
    /// CommunityDragon locale folder (`de_de`, `default` = en_US).
    private let locale: String
    private var loaded: (augments: [Int: AugmentInfo], validUntil: Date)?
    private var inFlight: Task<[Int: AugmentInfo], any Error>?
    private let now: @Sendable () -> Date
    private let logger = Logger(subsystem: "de.polleydigital.riftglass", category: "AugmentCatalog")

    public init(
        fetcher: any HTTPFetching = URLSessionFetcher(),
        cacheDirectory: URL = DataDragon.defaultCacheDirectory.deletingLastPathComponent()
            .appending(path: "cdragon", directoryHint: .isDirectory),
        locale: String = "de_de",
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.fetcher = fetcher
        self.locale = locale
        self.now = now
        cacheFile = cacheDirectory.appending(path: "cherry-augments-\(locale).json")
    }

    public func clearMemory() {
        loaded = nil
    }

    /// All augments with a rarity, by ID.
    public func augments() async throws -> [Int: AugmentInfo] {
        if let loaded, now() < loaded.validUntil {
            return loaded.augments
        }
        if let running = inFlight {
            return try await running.value
        }
        let task = Task {
            let (result, freshUntil) = try await fileData()
            loaded = (result, freshUntil)
            return result
        }
        inFlight = task
        defer { inFlight = nil }
        return try await task.value
    }

    static func parse(_ data: Data) throws -> [Int: AugmentInfo] {
        let raw = try JSONDecoder().decode([RawAugment].self, from: data)
        let infos = raw.compactMap { entry -> AugmentInfo? in
            guard let id = entry.id, let name = entry.nameTRA,
                  // Riot names one augment "'   '" – without the entry OP.GG's name is used.
                  name.contains(where: \.isLetter),
                  let rarity = entry.rarity.flatMap(AugmentRarity.init(communityDragon:))
            else { return nil }
            return AugmentInfo(
                id: id,
                name: name,
                rarity: rarity,
                iconURL: entry.augmentSmallIconPath.flatMap(iconURL(forGamePath:)),
                traits: Set((entry.augmentDisplayTags ?? []).compactMap(AugmentTrait.init))
            )
        }
        // Never let a file in another shape replace a usable copy.
        guard !infos.isEmpty else { throw URLError(.cannotParseResponse) }
        return Dictionary(infos.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// `/lol-game-data/assets/ASSETS/UX/…/X_small.png` → lowercased path below `global/default/`.
    static func iconURL(forGamePath path: String) -> URL? {
        let prefix = "/lol-game-data/assets/"
        guard path.hasPrefix(prefix) else { return nil }
        return baseURL.appending(path: "default/" + path.dropFirst(prefix.count).lowercased())
    }

    /// Parsed augments and until when they count as fresh.
    private func fileData() async throws -> ([Int: AugmentInfo], Date) {
        let attributes = try? FileManager.default.attributesOfItem(atPath: cacheFile.path)
        let modified = attributes?[.modificationDate] as? Date
        let cached = try? Data(contentsOf: cacheFile)
        let parsedCache = cached.flatMap { try? Self.parse($0) }
        if let parsedCache, let modified, now().timeIntervalSince(modified) < Self.timeToLive {
            return (parsedCache, modified.addingTimeInterval(Self.timeToLive))
        }
        do {
            let data = try await fetcher.data(from: Self.baseURL.appending(path: "\(locale)/v1/cherry-augments.json"))
            let parsed = try Self.parse(data) // never cache an unusable answer
            try? FileManager.default.createDirectory(
                at: cacheFile.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try? data.write(to: cacheFile, options: .atomic)
            try? FileManager.default.setAttributes([.modificationDate: now()], ofItemAtPath: cacheFile.path)
            return (parsed, now().addingTimeInterval(Self.timeToLive))
        } catch {
            guard let parsedCache else { throw error }
            logger.notice("CommunityDragon unavailable, using cached augments")
            return (parsedCache, now().addingTimeInterval(Self.retryInterval))
        }
    }
}

/// All optional: one incomplete entry must not drop every augment.
private struct RawAugment: Decodable {
    let id: Int?
    let nameTRA: String?
    let augmentSmallIconPath: String?
    let rarity: String?
    let augmentDisplayTags: [String]?
}
